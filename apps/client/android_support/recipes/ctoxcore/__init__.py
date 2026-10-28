# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright © 2026 The TokTok team
"""python-for-android recipe for c-toxcore."""
import os
from os.path import join

from pythonforandroid.recipe import Recipe


class CToxcoreRecipe(Recipe):  # type: ignore[misc]
    """Use the static toxcore and its libraries in $TOXCORE_ANDROID/ABI.

    c-toxcore builds them (other/android), and android_support/nix/shell.nix
    sets TOXCORE_ANDROID.
    """

    name = "ctoxcore"
    version = "android"
    url = None

    def get_install_dir(self, arch: object) -> str:
        return os.path.realpath(
            join(os.environ["TOXCORE_ANDROID"], arch.arch))  # type: ignore[attr-defined]

    def build_arch(self, arch: object) -> None:
        pass


recipe = CToxcoreRecipe()
