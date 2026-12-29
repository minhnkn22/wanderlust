// The large files of the page over a line that breaks. Godot asks for its game once, in one piece of a hundred megabytes, and when the line breaks on the way there is no game.
// pack.mjs cuts what is large and says so in pieces.js (window.atumPieces: the name of a file -> [[piece, bytes], ...]). Whoever fetches such a file gets it whole: a piece that does not come,
// or stops coming, is asked for again and goes on where it broke. Pieces that have come are in the browser's own store, so a page that is opened again need not fetch them either.
//
//   atumSteady.broken   how often it broke     atumSteady.waits   whether it waits now, for the page to say so
(() => {
  const plain = window.fetch, state = window.atumSteady = { broken: 0, waits: false, patience: 20000, optionalPatience: 8000, tries: 40, pause: 1000 }
  const rest = (ms) => new Promise((then) => setTimeout(then, ms))
  // One look at a piece: hands over what is new in it. True if all of it has come.
  const look = async (address, size, given, take) => {
    const line = new AbortController()
    let clock
    const alive = () => { clearTimeout(clock); clock = setTimeout(() => line.abort(), state.patience) }
    alive()
    try {
      const answer = await plain(address, { signal: line.signal })
      if (answer.status !== 200) throw new Error(`${address}: ${answer.status}`)
      const from = answer.body.getReader()
      let at = 0
      for (let one; !(one = await from.read()).done;) {
        alive()
        const fresh = one.value.subarray(Math.max(0, Math.min(one.value.length, given - at)))
        at += one.value.length
        if (at > size) throw new Error(`${address}: another file`)
        if (fresh.length) { given = at; state.waits = false; take(fresh) }
      }
      if (at !== size) throw new Error(`${address}: ${at} of ${size}`)
    } finally { clearTimeout(clock) }
  }
  const whole = (folder, pieces) => new ReadableStream({
    async start(out) {
      for (const [name, size] of pieces) {
        let given = 0
        for (let tries = 0; given < size;) {
          try { await look(folder + name, size, given, (bytes) => { given += bytes.length; tries = 0; out.enqueue(bytes) }) } catch (why) {
            state.broken++
            state.waits = true
            if (++tries > state.tries) return out.error(why)
            await rest(Math.min(state.pause * tries, 10 * state.pause))
          }
        }
      }
      out.close()
    },
  })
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
    return pieces ? Promise.resolve(new Response(whole(folder ?? '', pieces), { headers: { 'content-type': name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream' } })) : plain(what, how)
  }
})()
