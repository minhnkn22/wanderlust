// Godot 4.7's page copies every pack once more when it lays it into the browser's file system (`new Uint8Array(buffer)`, then a write that copies). For a pack of 300 MB that is 300 MB too
// many at the worst moment, and a phone ends the page there. own() lets the file system take the bytes that came, without a copy. Only for the files named, and only when the buffer is theirs
// alone: a save, a part of a buffer or the engine's own memory is copied as before.
//
// `temporary`, a RegExp for paths, is for a game that mounts a pack, makes everything from it once and never reads it again. Write null to such a path when that is done: the file goes and its
// memory with it, at once. Removing the file alone left 363 MB standing until the browser next tidied up. Whatever Godot still reads from it later fails, so the game must hold what it needs.
//
// Fails if Godot's line is not there exactly once. Called again with other files, the new ones count. pack.mjs leaves a page alone that somebody turned before it.
const CALL = 'FS.writeFile(path,new Uint8Array(buffer))'
const MARK = '/*atum:own*/', END = '/*:atum*/'

export const owned = (js) => js.includes(MARK)

export function own(js, names, temporary = null) {
  if (owned(js)) js = js.slice(0, js.indexOf(MARK)) + CALL + js.slice(js.indexOf(END) + END.length)
  if (js.split(CALL).length !== 2) throw new Error("Expected Godot's line that writes a file exactly once in index.js")
  const ours = `${JSON.stringify(names)}.includes(path)`, goes = temporary ? `${temporary}.test(path)` : 'false'
  const drop = '(()=>{const n=FS.analyzePath(path).object,b=n&&n.contents&&n.contents.buffer;if(!n)return;FS.unlink(path);n.contents=null;n.usedBytes=0;if(b&&b!==HEAPU8.buffer&&b.transfer)b.transfer(0)})()'
  return js.replace(CALL, () => `${MARK}(buffer&&buffer.atumMount?buffer.atumMount(FS,path):buffer===null&&${goes}?${drop}:` +
    `(${ours}||${goes})&&buffer instanceof ArrayBuffer&&buffer!==HEAPU8.buffer?FS.writeFile(path,new Uint8Array(buffer),{canOwn:true}):` +
    `(${ours}||${goes})&&buffer instanceof Uint8Array&&buffer.byteLength===buffer.buffer.byteLength&&buffer.buffer!==HEAPU8.buffer?FS.writeFile(path,buffer,{canOwn:true}):${CALL})${END}`)
}
