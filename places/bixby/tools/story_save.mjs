// Run in the page with page.evaluate. The command is queued, and Godot syncs to IDBFS
// asynchronously after closing the file. A reload needs both halves to have finished.
export function saveForReload(timeoutMs) {
  // Godot 4.7 mounts /userfs, then puts user:// inside the exported project's directory.
  const file = '/userfs/godot/app_userdata/Wanderlust/story-preview-v1.auto'
  return new Promise((resolve) => {
    let db, before, sent, poll, finished = false
    let stage = 'opening /userfs'
    const end = (ok, why) => {
      if (finished) return
      finished = true
      clearTimeout(deadline)
      clearTimeout(poll)
      db?.close()
      resolve({ ok, message: `IndexedDB ${file} ${why} (${stage})` })
    }
    const deadline = setTimeout(() => end(false, `timed out after ${timeoutMs} ms`), timeoutMs)
    const fail = (event) => end(false, event.target.error?.message ?? 'read failed')
    const check = () => {
      if (finished) return
      if (sent && window.__storyCmds.includes('save')) {
        stage = 'save still queued'
        poll = setTimeout(check, 50)
        return
      }
      const tx = db.transaction('FILE_DATA', 'readonly')
      const row = tx.objectStore('FILE_DATA').get(file)
      tx.onabort = fail
      tx.oncomplete = () => {
        if (finished) return
        const stamp = Number(row.result?.timestamp)
        if (!sent) {
          before = stamp
          sent = Date.now()
          window.storyDebug.saveNow()
          check()
          return
        }
        const bytes = row.result?.contents
        stage = `timestamp ${stamp}, requested ${sent}, ${bytes?.byteLength ?? 0} bytes`
        // Only accept a fresh primary file, never a reserve or an earlier autosave.
        if (stamp >= sent && stamp !== before && bytes?.byteLength > 44 && new TextDecoder().decode(bytes.slice(0, 8)) === 'ATUMKEEP') {
          sessionStorage.setItem('storyKeepSave', '1')
          end(true, 'saved')
        } else {
          poll = setTimeout(check, 50)
        }
      }
    }
    const open = indexedDB.open('/userfs')
    open.onupgradeneeded = () => open.transaction.abort() // do not create an empty database
    open.onerror = fail
    open.onsuccess = () => {
      db = open.result
      if (finished) return db.close()
      if (!db.objectStoreNames.contains('FILE_DATA')) return end(false, 'missing FILE_DATA')
      if (!window.storyDebug?.saveNow || !Array.isArray(window.__storyCmds)) return end(false, 'missing save command')
      stage = 'reading the previous timestamp'
      check()
    }
  })
}
