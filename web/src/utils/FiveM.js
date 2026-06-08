const IS_NUI = typeof GetParentResourceName === 'function';

export function callNui(action, data, handler) {
  if (!IS_NUI) {
    if (action === 'get_config') {
      window.postMessage(
        {
          action: 'config_data',
          data: {
            scaling: {
              height: { min: 0.25, max: 2.0 },
              body: { min: 0.75, max: 1.3 },
            },
            current: { height: 1.0, body: 1.0 },
            heading: 0,
            ui: {
              title: 'Character Scale',
              subtitle: "Adjust your character's height and build",
              brand: '#3ECBFF',
              panelBg: '#0B0E13',
              surfaceBg: '#10141B',
              presets: [
                { name: 'Child',    height: 0.65 },
                { name: 'Petite',   height: 0.88 },
                { name: 'Default',  height: 1.00 },
                { name: 'Tall',     height: 1.12 },
                { name: 'Towering', height: 1.25 },
                { name: 'Giant',    height: 1.40 },
              ],
            },
          },
        },
        '*'
      );
    }
    if (handler) handler({});
    return;
  }

  fetch(`https://${GetParentResourceName()}/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data || {}),
  })
    .then((r) => r.json())
    .then((r) => { if (handler) handler(r); })
    .catch(() => {});
}

export function onNui(handler) {
  const listener = (event) => handler(event.data || {});
  window.addEventListener('message', listener);
  return () => window.removeEventListener('message', listener);
}

export function isNui() {
  return IS_NUI;
}
