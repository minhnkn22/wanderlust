// Large files of the page over a line that breaks. pack.mjs cuts packs into pieces
// and lists them in pieces.js (window.atumPieces: file -> [[piece, bytes], ...]).
// Fetches pieces through a bounded sliding window (6 desktop / 2 phone), verifies
// exact decoded lengths, resumes mid-piece after stream drops, caches decoded pieces
// on immutable /v-<hash>/ builds (except when shelf.js owns storage on phones), and
// exposes readPack() to fill a single pre-sized buffer without doubling memory.
//
//   atumSteady.broken   how often a piece failed    atumSteady.waits   whether any piece is retrying
//   atumSteady.once()   single-try fetch with a short deadline (e.g. optional programs.json)
//   atumSteady.piece()  verified single-piece fetch + Cache Storage (also used by shelf.js)
//   atumSteady.readPack(path, size, onProgress, parts?)   fills one pre-sized ArrayBuffer
(() => {
  const CACHE_PREFIX = 'atum-pck-'
  const plain = window.fetch.bind(window)
  const state = window.atumSteady = {
    broken: 0,
    waits: false,
    patience: 20000,
    optionalPatience: 8000,
    tries: 40,
    pause: 1000,
    concurrency: window.atumMobile ? 2 : 6,
    cache: { hits: 0, misses: 0, bytes: 0 },
  }
  const rest = (ms) => new Promise((then) => setTimeout(then, ms))

  let cachePromise = null
  let cacheWritable = true

  function versionedCacheName() {
    const base = typeof document !== 'undefined' ? document.baseURI ?? '' : ''
    const match = base.match(/\/(v-[0-9a-f]{12})\/$/i)
    return match ? CACHE_PREFIX + match[1].toLowerCase() : null
  }

  function openPieceCache() {
    const name = versionedCacheName()
    if (!name) return null
    let store
    try { store = typeof caches !== 'undefined' ? caches : null } catch { return null }
    if (!store) return null
    // On phones shelf.js stores pieces in IndexedDB; clear Cache Storage copies so storage is not doubled.
    if (window.atumShelf) {
      cachePromise ??= Promise.resolve().then(() => store.keys()).then((keys) => Promise.all(
        keys.filter((k) => k.startsWith(CACHE_PREFIX)).map((k) => store.delete(k).catch(() => {}))
      )).then(() => null).catch(() => null)
      return cachePromise
    }
    if (!cachePromise) {
      cachePromise = Promise.resolve().then(() => store.open(name)).then((cache) => {
        if (typeof store.keys === 'function') {
          store.keys().then((keys) => Promise.all(
            keys.filter((k) => k.startsWith(CACHE_PREFIX) && k !== name)
              .map((k) => store.delete(k).catch(() => {}))
          )).catch(() => {})
        }
        return cache
      }).catch(() => null)
    }
    return cachePromise
  }

  function cacheKeyFor(url) {
    try {
      const base = typeof document !== 'undefined' ? document.baseURI : undefined
      return typeof URL === 'function' && base ? new URL(url, base).href : url
    } catch { return url }
  }

  function joinUrl(folder, name) {
    if (!folder) return name
    if (typeof URL === 'function' && /^[a-z]+:/i.test(folder)) return new URL(name, folder).href
    return folder + name
  }

  // Fetch one verified piece of exact decoded length `size`.
  // When `resume` ({ buf, given, onProgress }) is provided, mid-stream drops keep
  // already-received bytes and skip them on retry; a clean short EOF resets to 0.
  state.piece = async (url, size, retry = false, externalSignal = null, resume = null) => {
    const cache = await openPieceCache()
    const cacheKey = cache ? cacheKeyFor(url) : null
    if (cache && cacheKey) {
      if (retry) {
        cache.delete(cacheKey).catch(() => {})
      } else if (!resume || resume.given === 0) {
        try {
          const cached = await cache.match(cacheKey)
          if (cached) {
            const bytes = new Uint8Array(await cached.arrayBuffer())
            if (bytes.byteLength === size) {
              state.cache.hits++
              state.cache.bytes += size
              return bytes
            }
            cache.delete(cacheKey).catch(() => {})
          }
        } catch { /* fall back to network */ }
      }
    }

    const line = typeof AbortController === 'function' ? new AbortController() : null
    const onAbort = () => line?.abort()
    if (externalSignal) {
      if (externalSignal.aborted) line?.abort()
      else externalSignal.addEventListener('abort', onAbort, { once: true })
    }
    let clock
    const alive = () => {
      clearTimeout(clock)
      clock = setTimeout(() => line?.abort(), state.patience)
    }
    alive()

    try {
      const opts = line ? { signal: line.signal } : {}
      if (retry) opts.cache = 'reload'
      const answer = await plain(url, opts)
      alive()
      if (answer.status !== 200) {
        await answer.body?.cancel?.().catch(() => {})
        throw new Error(`${url}: HTTP ${answer.status}`)
      }
      let bytes
      if (!answer.body) {
        bytes = new Uint8Array(await answer.arrayBuffer())
        if (bytes.byteLength > size) throw new Error(`${url}: oversized piece`)
        if (bytes.byteLength !== size) {
          if (resume) { resume.given = 0; resume.buf = null }
          throw new Error(`${url}: ${bytes.byteLength} of ${size} bytes`)
        }
      } else {
        const reader = answer.body.getReader()
        let at = 0
        let given = resume ? resume.given : 0
        bytes = resume ? resume.buf : null
        for (;;) {
          const { done, value } = await reader.read()
          if (done) break
          alive()
          const len = value.byteLength
          if (!len) continue
          if (at + len > size) {
            await reader.cancel().catch(() => {})
            throw new Error(`${url}: oversized piece`)
          }
          // Avoid allocating and copying when a full piece arrives in one chunk.
          if (given === 0 && at === 0 && len === size) {
            bytes = value
            at = given = len
            if (resume) { resume.buf = bytes; resume.given = given; resume.onProgress?.() }
            continue
          }
          const skip = Math.max(0, Math.min(len, given - at))
          const fresh = skip ? value.subarray(skip) : value
          at += len
          if (fresh.length) {
            if (!bytes) {
              bytes = new Uint8Array(size)
              if (resume) resume.buf = bytes
            }
            bytes.set(fresh, given)
            given += fresh.length
            if (resume) { resume.given = given; resume.onProgress?.() }
          }
        }
        if (at !== size) {
          // A clean short EOF means the response itself was truncated, not dropped mid-flight.
          if (resume) { resume.given = 0; resume.buf = null }
          throw new Error(`${url}: ${at} of ${size} bytes`)
        }
        bytes ??= new Uint8Array(0)
      }

      state.cache.misses++
      state.cache.bytes += size
      if (cache && cacheKey && cacheWritable) {
        cache.put(cacheKey, new Response(bytes, {
          headers: { 'Content-Type': 'application/octet-stream' },
        })).catch((error) => {
          if (error?.name === 'QuotaExceededError') cacheWritable = false
        })
      }
      return bytes
    } finally {
      clearTimeout(clock)
      externalSignal?.removeEventListener('abort', onAbort)
    }
  }

  function whole(folder, pieces, contentType = 'application/octet-stream') {
    const total = pieces.reduce((sum, [, size]) => sum + size, 0)
    const abort = typeof AbortController === 'function' ? new AbortController() : null
    const inflight = new Map()
    let next = 0, started = 0, retrying = 0, stopped = false

    async function loadPiece(index) {
      const [name, size] = pieces[index]
      const url = joinUrl(folder, name)
      let failed = false
      let tries = 0
      let furthest = 0
      const resume = {
        buf: null,
        given: 0,
        onProgress() {
          // A clean short response restarts at zero. Repeating the same prefix
          // must not reset the retry budget forever.
          if (resume.given > furthest) {
            furthest = resume.given
            tries = 0
          }
          if (failed) {
            failed = false
            retrying--
            state.waits = retrying > 0
          }
        },
      }
      try {
        for (;;) {
          if (stopped) return { ok: false, error: new Error('Aborted') }
          try {
            const bytes = await state.piece(url, size, tries > 0, abort?.signal, resume)
            return { ok: true, bytes }
          } catch (error) {
            if (stopped) return { ok: false, error }
            state.broken++
            if (!failed) { failed = true; retrying++ }
            state.waits = true
            if (++tries > state.tries) return { ok: false, error }
            await rest(Math.min(state.pause * tries, 10 * state.pause))
          }
        }
      } finally {
        if (failed) {
          retrying--
          state.waits = retrying > 0
        }
      }
    }

    function fill() {
      const limit = Math.max(1, Number(state.concurrency) || 1)
      while (!stopped && started < pieces.length && inflight.size < limit) {
        const index = started++
        inflight.set(index, loadPiece(index))
      }
    }

    const stream = new ReadableStream({
      start() { fill() },
      async pull(out) {
        if (next >= pieces.length) { out.close(); return }
        fill()
        const result = await inflight.get(next)
        inflight.delete(next)
        next++
        if (!result.ok) {
          stopped = true
          abort?.abort()
          inflight.clear()
          throw result.error
        }
        fill()
        out.enqueue(result.bytes)
        if (next === pieces.length) out.close()
      },
      cancel() {
        stopped = true
        abort?.abort()
        inflight.clear()
      },
    }, { highWaterMark: 0 })

    return new Response(stream, {
      headers: {
        'content-type': contentType,
        'content-length': String(total),
      },
    })
  }

  // Fill one pre-sized allocation so Response.arrayBuffer() cannot double peak memory.
  state.readPack = async (path, size, progress, parts = null) => {
    if (!Number.isSafeInteger(size) || size <= 0) throw new Error('Missing game pack size')
    const pack = new Uint8Array(size)
    const folder = typeof path === 'string' && path.includes('/') ? path.slice(0, path.lastIndexOf('/') + 1) : ''
    const res = parts ? whole(folder, parts, 'application/octet-stream') : await window.fetch(path)
    if (!res.ok) throw new Error(`${path}: HTTP ${res.status}`)
    const reader = res.body.getReader()
    let offset = 0
    try {
      for (;;) {
        const { value, done } = await reader.read()
        if (done) break
        if (value.length > size - offset) throw new Error('Oversized game pack')
        pack.set(value, offset)
        offset += value.length
        if (progress) progress(offset / size)
      }
      if (offset !== size) throw new Error('Truncated game pack')
      return pack.buffer
    } catch (error) {
      await reader.cancel().catch(() => {})
      throw error
    }
  }

  // Optional single-try text fetch with its own short deadline, outside the retry loop (e.g. programs.json).
  state.once = async (address, ms = state.optionalPatience) => {
    const line = new AbortController()
    const clock = setTimeout(() => line.abort(), ms)
    try {
      const answer = await plain(address, { signal: line.signal })
      return answer.ok ? await answer.text() : null
    } finally { clearTimeout(clock) }
  }

  window.fetch = (what, how) => {
    const [, folder, name] = typeof what === 'string' ? what.match(/^([^?]*\/)?([^/?]+)$/) ?? [] : []
    const pieces = Object.hasOwn(window.atumPieces ?? {}, name ?? '') ? window.atumPieces[name] : null
    return pieces
      ? Promise.resolve(whole(folder ?? '', pieces, name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream'))
      : plain(what, how)
  }
})()
