import 'dart:js_interop';

import 'page_unload_stub.dart' show RemovePageUnloadListener;

@JS('window.addEventListener')
external void _addEventListener(JSString type, JSFunction listener);

@JS('window.removeEventListener')
external void _removeEventListener(JSString type, JSFunction listener);

extension type _BeforeUnloadEvent(JSObject _) implements JSObject {
  external void preventDefault();
  external set returnValue(JSString value);
}

/// Activa el aviso nativo al recargar la página o cerrar la pestaña.
RemovePageUnloadListener listenForPageUnload(bool Function() hasChanges) {
  final type = 'beforeunload'.toJS;
  final listener = ((_BeforeUnloadEvent event) {
    if (!hasChanges()) return;
    event.preventDefault();
    event.returnValue = ''.toJS;
  }).toJS;
  _addEventListener(type, listener);
  return () => _removeEventListener(type, listener);
}
