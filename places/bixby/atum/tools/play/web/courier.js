// Fetches files in a worker of its own, so that they go on coming while the game is busy setting itself up. A game that fetches by itself reads a little in each frame and nothing in the seconds
// without one. onward/later.gd uses this if the page has it.
//
//   atumCourier.ask(7, address)     atumCourier.come(7) -> bytes so far     atumCourier.code(7) -> -1 while it travels, 200, another answer, or 0 for none
//   atumCourier.take(7) -> an ArrayBuffer, once     atumCourier.drop(7)
window.atumCourier = (() => {
  const work = () => {
    const under = new Map()
    onmessage = async ({ data: { id, address } }) => {
      if (!address) return under.get(id)?.abort()
      const line = new AbortController()
      under.set(id, line)
      try {
        const answer = await fetch(address, { signal: line.signal })
        if (answer.status !== 200) { answer.body?.cancel(); return postMessage({ id, code: answer.status }) }
        const parts = [], from = answer.body.getReader()
        let come = 0, said = -Infinity
        for (let one; !(one = await from.read()).done;) {
          parts.push(one.value)
          come += one.value.length
          if (performance.now() - said > 200) { postMessage({ id, come }); said = performance.now() }
        }
        const whole = new Uint8Array(come)
        let at = 0
        for (const part of parts) { whole.set(part, at); at += part.length }
        postMessage({ id, come, code: 200, bytes: whole.buffer }, [whole.buffer])
      } catch { postMessage({ id, code: 0 }) } finally { under.delete(id) }
    }
  }
  const worker = new Worker(URL.createObjectURL(new Blob([`(${work})()`], { type: 'text/javascript' })))
  const rows = new Map()
  worker.onmessage = ({ data }) => { const row = rows.get(data.id); if (row) Object.assign(row, data) }
  return {
    ask(id, address) { rows.set(id, { come: 0, code: -1, bytes: null }); worker.postMessage({ id, address }) },
    come: (id) => rows.get(id)?.come ?? 0,
    code: (id) => rows.get(id)?.code ?? 0,
    take(id) { const { bytes } = rows.get(id); rows.delete(id); return bytes },
    drop(id) { if (rows.delete(id)) worker.postMessage({ id }) },
  }
})()
