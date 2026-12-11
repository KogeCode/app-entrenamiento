typedef RemovePageUnloadListener = void Function();

RemovePageUnloadListener listenForPageUnload(bool Function() hasChanges) =>
    () {};
