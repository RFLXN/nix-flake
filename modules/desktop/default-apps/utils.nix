rec {
  # xdg-open knows only the names shared-mime-info uses today, not their aliases.
  # Where a type was renamed, the lists therefore carry the new and the old name.
  mkMimeDefaults = desktopId: mimeTypes:
    builtins.listToAttrs (map (mime: {
      name = mime;
      value = [ desktopId ];
    }) mimeTypes);

  # Home Manager xdg.mimeApps value that makes the given MIME map both the
  # default and an added association.
  mkMimeApps = mimeDefaults: {
    enable = true;
    defaultApplications = mimeDefaults;
    associations.added = mimeDefaults;
  };
}
