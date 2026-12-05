#!/usr/bin/env python3
"""Production runtime identity must not admit local drifting toolchains."""
import copy
import unittest

import native_runtime


class NativeToolchainControls(unittest.TestCase):
    def setUp(self):
        self.linux = {'platform':'linux','compiler':'g++-13 (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0\n',
            'godot_cpp_commit':'101ae38034304346a46ea9ea84ae156d3e860496','scons':'4.10.1',
            'godot_cpp_library_sha256':'1'*64,'toolchain_drift':False,'windows_toolchain_archive_sha256':None}
        self.windows = dict(self.linux, platform='windows',
            compiler='clang version 23.1.0 (pinned source)\nTarget: x86_64-w64-windows-gnu\n',
            windows_toolchain_archive_sha256='cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65')

    def test_exact_desktop_scope_admits(self):
        native_runtime.verify_toolchain(self.linux,'linux')
        native_runtime.verify_toolchain(self.windows,'windows')

    def test_nonrelease_local_compiler_is_refused(self):
        value=dict(self.linux,compiler='g++ (Debian14.2.0-19) 14.2.0\n')
        with self.assertRaisesRegex(ValueError,'GCC13.3'):native_runtime.verify_toolchain(value,'linux')

    def test_drift_flag_cannot_be_suppressed_by_matching_version_text(self):
        for flag in [True,None,0,'false']:
            with self.subTest(flag=flag),self.assertRaisesRegex(ValueError,'scope'):
                native_runtime.verify_toolchain(dict(self.linux,toolchain_drift=flag),'linux')

    def test_cross_platform_or_unbound_library_is_refused(self):
        for patch in [{'platform':'windows'},{'godot_cpp_library_sha256':'missing'},{'scons':'4.10.0'}]:
            with self.subTest(patch=patch),self.assertRaises(ValueError):
                native_runtime.verify_toolchain(dict(self.linux,**patch),'linux')

    def test_windows_archive_and_target_are_required(self):
        for patch in [{'windows_toolchain_archive_sha256':'2'*64},
                {'compiler':'clang version 23.1.0 (pinned source)\nTarget: x86_64-unknown-linux-gnu\n'}]:
            with self.subTest(patch=patch),self.assertRaisesRegex(ValueError,'LLVM-MinGW'):
                native_runtime.verify_toolchain(dict(self.windows,**patch),'windows')

    def test_missing_historical_manifest_fields_are_not_inferred(self):
        value=copy.deepcopy(self.linux)
        del value['toolchain_drift']
        with self.assertRaisesRegex(ValueError,'scope'):native_runtime.verify_toolchain(value)


if __name__=='__main__':unittest.main()
