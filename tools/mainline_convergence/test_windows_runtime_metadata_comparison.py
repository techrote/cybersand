#!/usr/bin/env python3
"""Synthetic controls for the isolated PE comparison, never native execution."""
import struct
import unittest
from compare_windows_runtime_metadata import compare_bytes,parse_pe,raw_differences

def image(suffix=b"ABC123",debug_type=2):
    data=bytearray(2048)
    data[:2]=b"MZ"
    struct.pack_into("<I",data,0x3c,0x80)
    data[0x80:0x84]=b"PE\0\0"
    struct.pack_into("<HH",data,0x84,0x8664,2)
    struct.pack_into("<HH",data,0x94,240,0x2000)
    optional=0x98
    struct.pack_into("<H",data,optional,0x20b)
    struct.pack_into("<I",data,optional+108,16)
    struct.pack_into("<II",data,optional+112,0x2000,256)
    struct.pack_into("<II",data,optional+160,0x2100,28)
    at=optional+240
    data[at:at+8]=b".text\0\0\0"
    struct.pack_into("<IIII",data,at+8,512,0x1000,512,512)
    struct.pack_into("<I",data,at+36,0x60000020)
    at+=40
    data[at:at+8]=b".buildid"
    struct.pack_into("<IIII",data,at+8,1024,0x2000,1024,1024)
    struct.pack_into("<I",data,at+36,0x40000040)
    struct.pack_into("<I",data,1024+12,0x2040)
    name=b".cybersand_native.windows.x86_64.dll.partial."+suffix+b"\0"
    data[1088:1088+len(name)]=name
    struct.pack_into("<IIII",data,1280+12,debug_type,32,0x2140,1344)
    if debug_type==2:
        data[1344:1348]=b"RSDS"
        data[1348:1364]=b"a"*16
        struct.pack_into("<I",data,1364,1)
        data[1368:1372]=b"x\0\0\0"
    elif debug_type==16:
        struct.pack_into("<I",data,1344,28)
        data[1348:1376]=b"a"*28
    return data

class Controls(unittest.TestCase):
    def test_identical(self):
        value=compare_bytes(image(),image())
        self.assertEqual(value["classification"],"identical_bytes")
        self.assertEqual(value["raw_differences"]["changed_bytes"],0)

    def test_recognized_fields_only(self):
        a,b=image(),image(b"DEF456")
        for at in (0x88,0x98+64,1028,1284):
            struct.pack_into("<I",b,at,123)
        b[1348:1364]=b"b"*16
        result=compare_bytes(a,b)
        self.assertEqual(result["classification"],"declared_metadata_only")
        self.assertTrue(result["sections"][0]["raw_bytes_equal"])
        self.assertEqual({x["kind"] for x in result["changed_allowed_metadata"]},
            {"coff_timestamp","pe_checksum","export_timestamp","export_name",
             "debug_directory_timestamp","codeview_rsds_guid"})
        self.assertFalse(result["raw_differences"]["truncated"])

    def test_repro_hash_is_explicit(self):
        a,b=image(debug_type=16),image(debug_type=16)
        b[1348:1376]=b"b"*28
        result=compare_bytes(a,b)
        self.assertEqual(result["classification"],"declared_metadata_only")
        self.assertEqual(result["changed_allowed_metadata"][0]["kind"],"repro_debug_hash")

    def test_code_change_refuses(self):
        a,b=image(),image()
        b[520]=1
        result=compare_bytes(a,b)
        self.assertEqual(result["status"],"failed")
        self.assertFalse(result["sections"][0]["raw_bytes_equal"])

    def test_unrelated_data_change_refuses(self):
        a,b=image(),image()
        b[1500]=1
        self.assertEqual(compare_bytes(a,b)["status"],"failed")

    def test_opaque_build_id_does_not_normalize(self):
        a,b=image(debug_type=99),image(debug_type=99)
        b[1352]=1
        result=compare_bytes(a,b)
        self.assertEqual(result["status"],"failed")
        self.assertIsNone(result["full_pe"]["debug"][0]["recognized"])

    def test_changed_non_builder_name_refuses(self):
        a,b=image(),image()
        b[1088]=ord("X")
        self.assertEqual(compare_bytes(a,b)["status"],"failed")

    def test_executable_metadata_refuses(self):
        a=image()
        struct.pack_into("<I",a,0x98+240+40+36,0x60000040)
        with self.assertRaises(ValueError):
            parse_pe(a)

    def test_invalid_pe_and_truncation_refuse(self):
        for data in (b"",b"MZ"+b"\0"*510,image()[:1200]):
            with self.subTest(size=len(data)),self.assertRaises(ValueError):
                parse_pe(data)

    def test_debug_identity_age_does_not_normalize(self):
        a,b=image(),image()
        struct.pack_into("<I",b,1364,2)
        self.assertEqual(compare_bytes(a,b)["status"],"failed")

    def test_report_limit_is_explicit(self):
        result=raw_differences(bytes(70000),bytes([1])*70000)
        self.assertEqual(result["changed_bytes"],70000)
        self.assertTrue(result["truncated"])

if __name__=="__main__":
    unittest.main()
