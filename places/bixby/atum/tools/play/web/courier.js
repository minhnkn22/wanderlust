// Fetches files in a worker of its own, so that they go on coming while the game is busy setting itself up. A game that fetches by itself reads a little in each frame and nothing in the seconds
// without one. onward/later.gd uses this if the page has it.
//
//   atumCourier.ask(7, address, mode)   mode: '' | 'atex' | 'inflate' | 'keep': only into the browser's store
//   atumCourier.come(7) -> bytes so far     atumCourier.code(7) -> -1 while it travels, 200, another answer, or 0 for none
//   atumCourier.head(7) / atumCourier.peek(7) / atumCourier.inflated(7) / atumCourier.take(7) / atumCourier.drop(7)
window.atumCourier = (() => {
  const work = () => {
    const under = new Map()
    const readAll = async (stream, id, track) => {
      const parts = [], from = stream.getReader()
      let come = 0, said = -Infinity
      for (let one; !(one = await from.read()).done;) {
        parts.push(one.value)
        come += one.value.length
        if (track && performance.now() - said > 200) { postMessage({ id, come }); said = performance.now() }
      }
      const whole = new Uint8Array(come)
      let at = 0
      for (const part of parts) { whole.set(part, at); at += part.length }
      parts.length = 0
      return whole
    }
    onmessage = async ({ data: { id, address, mode } }) => {
      if (!address) return under.get(id)?.abort()
      const line = new AbortController()
      under.set(id, line)
      try {
        const answer = await fetch(address, { signal: line.signal })
        if (answer.status !== 200) { answer.body?.cancel(); return postMessage({ id, code: answer.status }) }
        if (mode === 'keep') {
          // Read to its end, so that the browser stores it, and thrown away: nobody waits for the bytes.
          let come = 0
          for (let from = answer.body.getReader(), one, said = 0; !(one = await from.read()).done;) {
            come += one.value.length
            if (performance.now() - said > 200) { postMessage({ id, come }); said = performance.now() }
          }
          return postMessage({ id, come, code: 200 })
        }
        let whole = await readAll(answer.body, id, true)
        const come = whole.byteLength
        if (mode === 'inflate' && typeof DecompressionStream === 'function') {
          try {
            const ds = new DecompressionStream('deflate')
            const inflated = await readAll(new Blob([whole]).stream().pipeThrough(ds), id, false)
            if (whole.buffer.transfer) whole.buffer.transfer(0)
            whole = null
            postMessage({ id, come, code: 200, inflated: true, bytes: inflated.buffer }, [inflated.buffer])
            return
          } catch {
            // Fall through and deliver raw bytes so the game's own inflate reports any real error.
          }
        }
        if (mode === 'atex' && whole.byteLength >= 16 && whole[0] === 0x41 && whole[1] === 0x54 && whole[2] === 0x45 && whole[3] === 0x58) {
          const head = whole.slice(0, 16)
          const body = whole.slice(16)
          if (whole.buffer.transfer) whole.buffer.transfer(0)
          postMessage({ id, come, code: 200, head: head.buffer, bytes: body.buffer }, [head.buffer, body.buffer])
          return
        }
        postMessage({ id, come, code: 200, bytes: whole.buffer }, [whole.buffer])
      } catch { postMessage({ id, code: 0 }) } finally { under.delete(id) }
    }
  }
  const worker = new Worker(URL.createObjectURL(new Blob([`(${work})()`], { type: 'text/javascript' })))
  const rows = new Map()
  const release = (buf) => { try { if (buf && buf.byteLength && typeof buf.transfer === 'function') buf.transfer(0) } catch {} }
  worker.onmessage = ({ data }) => { const row = rows.get(data.id); if (row) Object.assign(row, data) }
  return {
    ask(id, address, mode = '') { rows.set(id, { come: 0, code: -1, bytes: null, head: null, inflated: false }); worker.postMessage({ id, address, mode }) },
    come: (id) => rows.get(id)?.come ?? 0,
    code: (id) => rows.get(id)?.code ?? 0,
    inflated: (id) => !!rows.get(id)?.inflated,
    head(id, n = 16) {
      const row = rows.get(id)
      if (!row) return null
      if (row.head) return row.head
      if (!row.bytes || row.bytes.byteLength < n) return null
      return row.bytes.slice(0, n)
    },
    peek: (id) => rows.get(id)?.bytes ?? null,
    size: (id) => rows.get(id)?.bytes?.byteLength ?? 0,
    slice(id, start, end) {
      const buf = rows.get(id)?.bytes
      if (!buf || start >= buf.byteLength) return null
      return buf.slice(start, Math.min(end, buf.byteLength))
    },
    release: (buf) => release(buf),
    take(id, offset = 0) {
      const row = rows.get(id)
      if (!row) return null
      const { bytes } = row
      rows.delete(id)
      if (offset > 0 && bytes) {
        const out = bytes.slice(offset)
        release(bytes)
        return out
      }
      return bytes
    },
    drop(id) {
      const row = rows.get(id)
      if (!row) return
      release(row.head)
      release(row.bytes)
      rows.delete(id)
      worker.postMessage({ id })
    },
  }
})()
