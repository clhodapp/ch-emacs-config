# SPDX-License-Identifier: MIT
# Small emacsPackages overrides layered on top of emacs-overlay.
{
  pkgs,
  # Sources of the packages consumed as plain (non-flake) inputs, keyed by
  # package name; each has a package.nix under this directory.
  sources,
  ...
}:
self: super: {
  pr-review = self.callPackage ./pr-review/package.nix { src = sources.pr-review; };

  # An upstream bug fix, carried until upstream takes it.  It is not filed
  # as of 0.67.0.  `--replace-fail' means a source change that moves the
  # line breaks the build rather than silently skipping the patch.
  #
  # `adjustGlyph' scales a fallback-font glyph to fit the terminal cell, but
  # the scale has a floor and no ceiling.  When the fallback glyph is SMALLER
  # than the cell on every axis, all three ratios exceed 1, their minimum is
  # still above 1, and the glyph is scaled UP until the row outgrows the cell.
  # `ghostel--anchor-window' re-derives `window-start' from a pixel measurement
  # on every redraw, so a row that grows by a pixel shifts the whole viewport;
  # an animating TUI spinner then makes the buffer jitter several times a
  # second.
  #
  # Reached by weight, not by the glyph: Claude Code draws some spinner states
  # bold, Hack Nerd Font has none of the spinner asterisks, and while the
  # regular fallback is Unifont (which has no bold face), the bold fallback is
  # DejaVu Sans Mono Bold, smaller than the Hack cell on every side.  Measured:
  # bold frames realize 21px rows against a 19px cell, non-bold frames 19px.
  #
  # Drop the patch once upstream clamps the scale at 1.0.  Upstream handles
  # the oversized direction already (dakra/ghostel#407); this is the
  # undersized one.
  #
  # nixpkgs' `preBuild' installs `finalPackage.module', so patching the
  # module is enough for the elisp package to ship it.
  ghostel = super.ghostel.overrideAttrs (old: {
    passthru = old.passthru // {
      module = old.passthru.module.overrideAttrs (m: {
        postPatch = (m.postPatch or "") + ''
          substituteInPlace src/Renderer.zig \
            --replace-fail \
              'const computed_scale = @min(scale_width, @min(scale_ascent, scale_descent));' \
              'const computed_scale = @min(1.0, @min(scale_width, @min(scale_ascent, scale_descent)));'
        '';
      });
    };
  });

  # ghostel ships its evil integration under extensions/, which the
  # MELPA recipe of ghostel does not install (melpa's :defaults takes top-level .el only).
  # Build it from the same source as the core, so the two cannot drift:
  # this file advises ghostel internals, and a version skew between them
  # is what the vendored copy this replaces existed to paper over.
  evil-ghostel = self.callPackage ./evil-ghostel/package.nix {
    src = self.ghostel.src;
    inherit (self.ghostel) version;
  };

  # The consult extension lives under extensions/ too.  MELPA's separate
  # recipe for it would track ghostel's main branch on a separate schedule, so
  # it is built from the same source as the core for the same reason.
  consult-ghostel = self.callPackage ./consult-ghostel/package.nix {
    src = self.ghostel.src;
    inherit (self.ghostel) version;
  };

  shell-maker = super.shell-maker.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      sed -i "/(require 'org-faces)/a (declare-function org-format-latex \"org\" t)" markdown-overlays.el
    '';
  });
}
