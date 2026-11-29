// Racer voice lines the kids record themselves (record.html).
// Recordings are kept in this browser (IndexedDB), so a line recorded on the
// game computer plays in the very next race. They can also be saved as files
// and added to the game for everyone (see audio/README.md).

export const VOICE_LINES = [
  { id: 'pick', label: 'Picked!', hint: 'When you choose this racer. "Let\'s go!"' },
  { id: 'item', label: 'Using an item', hint: '"Take that!" or a big laugh' },
  { id: 'hit', label: 'Got hit', hint: '"Whoa!" "Hey!" "Not fair!"' },
  { id: 'win', label: 'Won the race', hint: '"I\'m the champion!"' },
  { id: 'finish', label: 'Finished (not first)', hint: '"Next time!"' },
];

const DB = 'leavitt-lanes';
const STORE = 'voices';

function open() {
  return new Promise((resolve, reject) => {
    if (!window.indexedDB) { reject(new Error('no storage')); return; }
    const r = indexedDB.open(DB, 1);
    r.onupgradeneeded = () => { r.result.createObjectStore(STORE); };
    r.onsuccess = () => resolve(r.result);
    r.onerror = () => reject(r.error);
  });
}

function run(mode, fn) {
  return open().then((db) => new Promise((resolve, reject) => {
    const tx = db.transaction(STORE, mode);
    const out = fn(tx.objectStore(STORE));
    tx.oncomplete = () => { db.close(); resolve(out && 'result' in out ? out.result : undefined); };
    tx.onerror = () => { db.close(); reject(tx.error); };
  }));
}

// data is an ArrayBuffer holding a .wav file
export const saveVoice = (racer, line, data) => run('readwrite', (s) => s.put(data, racer + '/' + line));
export const deleteVoice = (racer, line) => run('readwrite', (s) => s.delete(racer + '/' + line));

export async function loadRecordedVoices() {
  let keys, vals;
  await run('readonly', (s) => {
    const k = s.getAllKeys(), v = s.getAll();
    k.onsuccess = () => { keys = k.result; };
    v.onsuccess = () => { vals = v.result; };
  });
  return (keys || []).map((key, i) => {
    const [racer, line] = String(key).split('/');
    return { racer, line, data: vals[i] };
  }).filter((v) => v.data && v.data.byteLength);
}
