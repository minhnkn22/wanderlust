// One voice and one utterance per guide, independent of media playback.
export function narrator(synth, Utterance, fail) {
  let reading,
    suspended = false
  function stop() {
    if (!reading) return
    reading = null
    if (suspended) synth.resume()
    suspended = false
    synth.cancel()
  }
  function pause(value) {
    if (!reading || value === suspended) return
    suspended = value
    if (value) synth.pause()
    else synth.resume()
  }
  function speak(row) {
    stop()
    if (!synth || !Utterance) return fail()
    const line = new Utterance(
      [row.title, row.story, row.feature, row.detail]
        .filter(Boolean)
        .map((part) => (/[.?!]$/.test(part) ? part : part + '.'))
        .join(' ')
        .replace(/ · /g, ', '),
    )
    line.lang = 'en-US'
    const voice = synth
      .getVoices()
      .find((v) => v.localService && v.lang === 'en-US')
    if (voice) line.voice = voice
    line.rate = 0.96
    line.volume = 0.82
    line.onend = () => {
      if (reading === line) reading = null
    }
    line.onerror = () => {
      if (reading === line) {
        reading = null
        fail()
      }
    }
    reading = line
    try {
      synth.speak(line)
    } catch {
      line.onerror()
    }
  }
  return {
    speak,
    stop,
    pause,
    get busy() {
      return !!reading
    },
  }
}
