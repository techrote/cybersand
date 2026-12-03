#!/usr/bin/env python3
"""Inspect the two actual sequence-3 PE images; never replace their identities."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct

SOURCE = "6639cedf0ba6c357d871d0be56aaf5a8982a2f47"
EXPECTED_FULL = "8907bedeccf0d16c837c2fa9dde128efb8410a8eb80ae1f116029e89ab7ee5e3"
EXPECTED_PUBLISHED = "6d5f40342796784e5e755d149045409b9f7f3f6bad65f100252ff9ca9cdd6e0a"
MAX_FILE, MAX_DIFF_BYTES, MAX_DIFF_SPANS = 64*1024*1024, 65536, 4096
TEMP_EXPORT = re.compile(r"\.cybersand_native\.windows\.x86_64\.dll\.partial\.[A-Za-z0-9]{6}\Z")

def require(value, message):
    if not value:
        raise ValueError(message)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def parse_pe(data):
    require(512 <= len(data) <= MAX_FILE and data[:2] == b"MZ", "Invalid or oversized DOS image")
    def need(offset, size):
        require(0 <= offset <= len(data) and 0 <= size <= len(data)-offset, "PE field outside file")
    def u16(offset):
        need(offset, 2)
        return struct.unpack_from("<H", data, offset)[0]
    def u32(offset):
        need(offset, 4)
        return struct.unpack_from("<I", data, offset)[0]
    pe = u32(0x3c)
    need(pe, 24)
    require(pe >= 64 and data[pe:pe+4] == b"PE\0\0", "Missing PE signature")
    require(u16(pe+4) == 0x8664 and u16(pe+22) & 0x2000, "Expected AMD64 DLL")
    count, optional_size, optional = u16(pe+6), u16(pe+20), pe+24
    require(1 <= count <= 96 and optional_size >= 120, "Invalid PE header inventory")
    need(optional, optional_size)
    require(u16(optional) == 0x20b and u32(optional+108) >= 1, "Expected PE32+ export directory")
    section_start = optional+optional_size
    need(section_start, count*40)
    header_end, sections = section_start+count*40, []
    for index in range(count):
        at = section_start+index*40
        name = data[at:at+8].split(b"\0", 1)[0].decode("ascii")
        virtual_size, rva, size, offset = (u32(at+x) for x in (8,12,16,20))
        flags = u32(at+36)
        if size:
            require(offset >= header_end, "Section overlaps PE headers")
            need(offset, size)
            require(all(offset+size <= s["offset"] or s["offset"]+s["size"] <= offset
                        for s in sections if s["size"]), "Overlapping raw sections")
        sections.append(dict(index=index,name=name,rva=rva,virtual_size=virtual_size,
                             size=size,offset=offset,flags=flags,executable=bool(flags & 0x20000000)))
    require(any(s["executable"] and s["size"] for s in sections), "No executable section")
    def locate(rva, size):
        matches = [s for s in sections if s["rva"] <= rva
                   and rva-s["rva"] <= s["size"] and size <= s["size"]-(rva-s["rva"])]
        require(len(matches) == 1, "RVA is absent or ambiguous")
        section = matches[0]
        return section["offset"]+rva-section["rva"], section
    def noncode(offset, size):
        matches = [s for s in sections if s["offset"] <= offset
                   and offset-s["offset"] <= s["size"] and size <= s["size"]-(offset-s["offset"])]
        require(len(matches) == 1 and not matches[0]["executable"], "Metadata outside non-executable section")
    export_rva, export_size = u32(optional+112), u32(optional+116)
    require(export_rva and export_size >= 40, "Missing export directory")
    export, export_section = locate(export_rva, 40)
    require(not export_section["executable"], "Executable export directory")
    name_offset, name_section = locate(u32(export+12), 1)
    require(not name_section["executable"], "Executable export name")
    end = data.find(b"\0", name_offset, min(name_section["offset"]+name_section["size"],name_offset+256))
    require(end >= name_offset, "Unbounded export name")
    name = data[name_offset:end].decode("ascii")
    metadata = [dict(kind="coff_timestamp",offset=pe+8,size=4),
                dict(kind="pe_checksum",offset=optional+64,size=4),
                dict(kind="export_timestamp",offset=export+4,size=4),
                dict(kind="export_name",offset=name_offset,size=end-name_offset)]
    debug = []
    if u32(optional+108) > 6:
        require(optional_size >= 168, "Debug directory outside optional header")
        debug_rva, debug_size = u32(optional+160), u32(optional+164)
        require(bool(debug_rva) == bool(debug_size), "Incomplete debug directory")
        if debug_rva:
            require(debug_size % 28 == 0 and debug_size <= 28*64, "Unbounded debug directory")
            debug_offset, section = locate(debug_rva,debug_size)
            require(not section["executable"], "Executable debug directory")
            for at in range(debug_offset,debug_offset+debug_size,28):
                kind,size,rva,pointer = (u32(at+x) for x in (12,16,20,24))
                require(size <= 4096, "Unbounded debug data")
                need(pointer,size)
                row = dict(type=kind,offset=at,size=size,data_rva=rva,pointer=pointer,
                           timestamp=u32(at+4),sha256=digest(data[pointer:pointer+size]),
                           prefix_hex=data[pointer:pointer+min(size,64)].hex())
                metadata.append(dict(kind="debug_directory_timestamp",offset=at+4,size=4))
                if kind == 2 and size >= 24 and data[pointer:pointer+4] == b"RSDS":
                    noncode(pointer,size)
                    if rva:
                        require(locate(rva,size)[0] == pointer, "CodeView file/RVA mismatch")
                    row["recognized"]="codeview_rsds"
                    row["guid_hex"]=data[pointer+4:pointer+20].hex()
                    row["age"]=u32(pointer+20)
                    metadata.append(dict(kind="codeview_rsds_guid",offset=pointer+4,size=16))
                elif kind == 16 and size >= 5 and u32(pointer) == size-4 and size-4 <= 64:
                    noncode(pointer,size)
                    if rva:
                        require(locate(rva,size)[0] == pointer, "Repro file/RVA mismatch")
                    row["recognized"]="repro_length_prefixed_hash"
                    row["hash_hex"]=data[pointer+4:pointer+size].hex()
                    metadata.append(dict(kind="repro_debug_hash",offset=pointer+4,size=size-4))
                else:
                    row["recognized"]=None
                debug.append(row)
    require(all(a["offset"]+a["size"] <= b["offset"] or b["offset"]+b["size"] <= a["offset"]
                for i,a in enumerate(metadata) for b in metadata[i+1:]), "Overlapping metadata fields")
    return dict(pe_offset=pe,optional_size=optional_size,sections=sections,metadata=metadata,
                export_name=name,coff_timestamp=u32(pe+8),checksum=u32(optional+64),
                export_timestamp=u32(export+4),export_rva=export_rva,export_size=export_size,debug=debug)

def raw_differences(full,published):
    spans,current,changed,truncated = [],None,0,False
    for index in range(max(len(full),len(published))):
        different=index >= len(full) or index >= len(published) or full[index] != published[index]
        if different:
            changed += 1
            if current is None:
                current=index
        elif current is not None:
            if len(spans) < MAX_DIFF_SPANS and changed <= MAX_DIFF_BYTES:
                spans.append((current,index))
            else:
                truncated=True
            current=None
    if current is not None:
        if len(spans) < MAX_DIFF_SPANS and changed <= MAX_DIFF_BYTES:
            spans.append((current,max(len(full),len(published))))
        else:
            truncated=True
    return dict(changed_bytes=changed,truncated=truncated,
        ranges=[dict(offset=start,end=end,size=end-start,full_hex=full[start:min(end,len(full))].hex(),
                     published_hex=published[start:min(end,len(published))].hex()) for start,end in spans])

def compare_bytes(full,published):
    a,b=parse_pe(full),parse_pe(published)
    differences=raw_differences(full,published)
    errors,allowed=[],[]
    if len(full) != len(published):
        errors.append("File lengths differ")
    if a["sections"] != b["sections"]:
        errors.append("Section layouts differ")
    if a["metadata"] != b["metadata"]:
        errors.append("Metadata offsets, kinds or lengths differ")
    if (a["export_rva"],a["export_size"]) != (b["export_rva"],b["export_size"]):
        errors.append("Export directory layout differs")
    if a["export_name"] != b["export_name"] and not (
            TEMP_EXPORT.fullmatch(a["export_name"]) and TEMP_EXPORT.fullmatch(b["export_name"])):
        errors.append("Changed export names are not the exact builder-temporary pattern")
    if differences["truncated"]:
        errors.append("Raw differences exceed complete-report capacity")
    na,nb=bytearray(full),bytearray(published)
    if not errors:
        for field in a["metadata"]:
            start,end=field["offset"],field["offset"]+field["size"]
            if full[start:end] != published[start:end]:
                allowed.append(dict(**field,full_hex=full[start:end].hex(),published_hex=published[start:end].hex()))
            na[start:end]=b"\0"*field["size"]
            nb[start:end]=b"\0"*field["size"]
    normalized_equal=bytes(na)==bytes(nb)
    if not normalized_equal:
        errors.append("Bytes outside explicitly recognized metadata fields differ")
    sections=[]
    for left,right in zip(a["sections"],b["sections"]):
        la,lb=left["offset"],right["offset"]
        row=dict(index=left["index"],name=left["name"],executable=left["executable"],
            full_sha256=digest(full[la:la+left["size"]]),published_sha256=digest(published[lb:lb+right["size"]]),
            full_normalized_sha256=digest(na[la:la+left["size"]]),
            published_normalized_sha256=digest(nb[lb:lb+right["size"]]))
        row["raw_bytes_equal"]=row["full_sha256"]==row["published_sha256"]
        if row["executable"] and not row["raw_bytes_equal"]:
            errors.append("Executable section differs: "+row["name"])
        sections.append(row)
    return dict(schema="mainline-windows-runtime-metadata-diff-v1",status="failed" if errors else "passed",
        classification="unexplained_difference" if errors else ("identical_bytes" if full==published else "declared_metadata_only"),
        errors=errors,full_sha256=digest(full),published_sha256=digest(published),full_bytes=len(full),published_bytes=len(published),
        full_pe=a,published_pe=b,raw_differences=differences,changed_allowed_metadata=allowed,sections=sections,
        normalized_full_sha256=digest(na),normalized_published_sha256=digest(nb),normalized_bytes_equal=normalized_equal,
        scope="Whole-file comparison; only declared PE timestamps/checksum, bounded builder export name, parsed CodeView GUID or length-prefixed REPRO hash may normalize in memory. Actual runtime identities remain distinct.")

def read_bounded(path):
    before=path.stat()
    require(path.is_file() and 512 <= before.st_size <= MAX_FILE,"Input outside bounded DLL range")
    data=path.read_bytes()
    after=path.stat()
    require(len(data)==before.st_size==after.st_size and before.st_mtime_ns==after.st_mtime_ns,
            "Input changed during comparison")
    return data

def compare_files(full_path,published_path):
    full_path,published_path=Path(full_path),Path(published_path)
    report=compare_bytes(read_bounded(full_path),read_bounded(published_path))
    report.update(application_source=SOURCE,expected_full_sha256=EXPECTED_FULL,
                  expected_published_sha256=EXPECTED_PUBLISHED,
                  full_path=str(full_path.resolve()),published_path=str(published_path.resolve()))
    if report["full_sha256"] != EXPECTED_FULL or report["published_sha256"] != EXPECTED_PUBLISHED:
        report["errors"].append("Inputs differ from the authenticated sequence-3 identities")
        report["status"]="failed"
        report["classification"]="identity_mismatch"
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--full",type=Path,required=True)
    parser.add_argument("--published",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    try:
        report=compare_files(args.full,args.published)
    except (OSError,ValueError,UnicodeError,struct.error) as error:
        report=dict(schema="mainline-windows-runtime-metadata-diff-v1",status="failed",
                    classification="invalid_input",errors=[str(error)])
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print("WINDOWS_RUNTIME_METADATA_COMPARISON "+json.dumps({k:report[k] for k in
        ("status","classification","errors")},sort_keys=True))
    return int(report["status"]!="passed")

if __name__=="__main__":
    raise SystemExit(main())
