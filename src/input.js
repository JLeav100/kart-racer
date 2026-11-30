// Input: Xbox controllers (Gamepad API, "standard" mapping) plus two keyboard
// layouts for testing. Every device produces the same simple state object so
// the rest of the game never cares where input came from.

const DEAD_ZONE = 0.15;

// Keyboard layouts (KeyboardEvent.code values).
export const KEYBOARD_LAYOUTS = [
  {
    id: 'kb1', label: 'Keyboard 1',
    left: ['KeyA'], right: ['KeyD'], up: ['KeyW'], down: ['KeyS'],
    gas: ['KeyW'], brake: ['KeyS'], drift: ['Space', 'ShiftLeft'], item: ['KeyE'],
    confirm: ['Space'], back: ['KeyX'], assist: ['KeyQ'], start: ['Escape'], sound: ['KeyM'],
  },
  {
    id: 'kb2', label: 'Keyboard 2',
    left: ['ArrowLeft'], right: ['ArrowRight'], up: ['ArrowUp'], down: ['ArrowDown'],
    gas: ['ArrowUp'], brake: ['ArrowDown'], drift: ['ShiftRight', 'Slash'], item: ['Period'],
    confirm: ['Enter'], back: ['Backspace'], assist: ['Quote'], start: ['Escape'], sound: [],
  },
];

const BUTTONS = ['left', 'right', 'up', 'down', 'gas', 'brake', 'drift', 'item', 'confirm', 'back', 'assist', 'start', 'sound'];

function emptyState() {
  const s = { steer: 0, gasAmt: 0, brakeAmt: 0 };
  for (const b of BUTTONS) s[b] = false;
  return s;
}

export class Input {
  constructor() {
    this.keys = new Set();
    this.devices = new Map(); // id -> { id, label, type, index, connected, cur, prev }
    const gameKeys = new Set(KEYBOARD_LAYOUTS.flatMap((l) => BUTTONS.flatMap((b) => l[b])));
    window.addEventListener('keydown', (e) => {
      if (gameKeys.has(e.code)) e.preventDefault();
      this.keys.add(e.code);
    });
    window.addEventListener('keyup', (e) => this.keys.delete(e.code));
    window.addEventListener('blur', () => this.keys.clear());
  }

  _store(id, label, type, index, state) {
    let d = this.devices.get(id);
    if (!d) {
      d = { id, label, type, index, connected: true, cur: emptyState(), prev: emptyState() };
      this.devices.set(id, d);
    }
    d.prev = d.cur;
    d.cur = state;
    d.connected = true;
    d.index = index;
  }

  poll() {
    for (const l of KEYBOARD_LAYOUTS) {
      const s = emptyState();
      for (const b of BUTTONS) s[b] = l[b].some((c) => this.keys.has(c));
      s.steer = (s.right ? 1 : 0) - (s.left ? 1 : 0);
      s.gasAmt = s.gas ? 1 : 0;
      s.brakeAmt = s.brake ? 1 : 0;
      this._store(l.id, l.label, 'keyboard', -1, s);
    }

    const seen = new Set();
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    for (const gp of pads) {
      if (!gp || !gp.connected) continue;
      const id = 'gp' + gp.index;
      seen.add(id);
      const btn = (i) => !!gp.buttons[i] && (gp.buttons[i].pressed || gp.buttons[i].value > 0.5);
      const val = (i) => (gp.buttons[i] ? gp.buttons[i].value : 0);
      let ax = gp.axes[0] || 0;
      ax = Math.abs(ax) < DEAD_ZONE ? 0 : (ax - Math.sign(ax) * DEAD_ZONE) / (1 - DEAD_ZONE);
      const ay = gp.axes[1] || 0;
      const s = emptyState();
      s.left = btn(14) || ax < -0.6;
      s.right = btn(15) || ax > 0.6;
      s.up = btn(12) || ay < -0.6;
      s.down = btn(13) || ay > 0.6;
      s.steer = Math.max(-1, Math.min(1, ax + (btn(15) ? 1 : 0) - (btn(14) ? 1 : 0)));
      s.gasAmt = Math.max(btn(0) ? 1 : 0, val(7));        // A or right trigger
      s.brakeAmt = Math.max(btn(1) ? 1 : 0, val(6));      // B or left trigger
      s.gas = s.gasAmt > 0.1;
      s.brake = s.brakeAmt > 0.1;
      s.drift = btn(4) || btn(5);                          // either bumper
      s.item = btn(2);                                     // X
      s.assist = btn(3);                                   // Y
      s.confirm = btn(0);                                  // A
      s.back = btn(1);                                     // B
      s.start = btn(9);                                    // Menu
      s.sound = btn(8);                                    // View (the two-squares button)
      this._store(id, 'Controller ' + (gp.index + 1), 'gamepad', gp.index, s);
    }
    for (const d of this.devices.values()) {
      if (d.type === 'gamepad' && !seen.has(d.id) && d.connected) {
        d.connected = false;
        d.prev = d.cur;
        d.cur = emptyState();
      }
    }
  }

  ids() {
    return [...this.devices.values()].filter((d) => d.connected).map((d) => d.id);
  }

  state(id) {
    const d = this.devices.get(id);
    return d ? d.cur : emptyState();
  }

  pressed(id, button) {
    const d = this.devices.get(id);
    return !!d && d.cur[button] && !d.prev[button];
  }

  anyPressed(button) {
    for (const d of this.devices.values()) if (d.cur[button] && !d.prev[button]) return d.id;
    return null;
  }

  label(id) {
    const d = this.devices.get(id);
    return d ? d.label : '';
  }

  isConnected(id) {
    const d = this.devices.get(id);
    return !!d && d.connected;
  }

  rumble(id, strong = 0.5, weak = 0.5, ms = 120) {
    const d = this.devices.get(id);
    if (!d || d.type !== 'gamepad') return;
    try {
      const gp = navigator.getGamepads()[d.index];
      const p = gp && gp.vibrationActuator && gp.vibrationActuator.playEffect &&
        gp.vibrationActuator.playEffect('dual-rumble', { duration: ms, strongMagnitude: strong, weakMagnitude: weak });
      if (p && p.catch) p.catch(() => {});
    } catch (e) { /* rumble is optional */ }
  }
}
