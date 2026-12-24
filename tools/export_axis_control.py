"""Run in CODESYS Scripting to export AxisControl.fbslib as PLCopen XML."""

from __future__ import print_function

import argparse
import io
import os
import re
import sys
import tempfile
import uuid

from scriptengine import DutType, projects


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "AxisControl.fbslib")
BLOCK = "AxisCtrl"
DUTS = (
    ("AxisActual", DutType.Structure),
    ("AxisBlend", DutType.Enumeration),
    ("AxisData", DutType.Structure),
    ("AxisDemand", DutType.Structure),
    ("AxisDynamics", DutType.Structure),
    ("AxisFault", DutType.Enumeration),
    ("AxisMode", DutType.Enumeration),
    ("AxisResult", DutType.Enumeration),
    ("AxisState", DutType.Enumeration),
)
IDENTIFIER = re.compile(r"\b[A-Za-z_][A-Za-z_0-9]*\b")


def read_source(path):
    with io.open(path, encoding="utf-8") as source:
        return source.read()


def set_source(obj, path, names, end_keyword=None):
    source = read_source(path)
    source = IDENTIFIER.sub(lambda match: names.get(match.group(0).lower(), match.group(0)), source)
    declaration, body = source, ""
    if end_keyword:
        source, separator, trailing = source.rpartition(end_keyword)
        if not separator or trailing.strip():
            raise ValueError("Expected {} at the end of {}".format(end_keyword, path))
        # The declaration is the header and all leading VAR blocks. METHODs
        # with no variables have only a header before the implementation.
        lines = source.splitlines(True)
        end = 1
        while end < len(lines):
            if not lines[end].strip():
                end += 1
                continue
            if not re.match(r"^VAR(?:_\w+)?\b", lines[end].strip()):
                break
            while lines[end].strip() != "END_VAR":
                end += 1
            end += 1
        declaration = "".join(lines[:end])
        body = "".join(lines[end:])
    obj.textual_declaration.replace(declaration.strip())
    if end_keyword:
        obj.textual_implementation.replace(body.strip())


def create_objects(parent, prefix):
    type_names = [name for name, _ in DUTS] + [BLOCK]
    names = {name.lower(): prefix + name for name in type_names}
    folder_name = prefix + "AxisControl"
    parent.create_folder(folder_name)
    folder = parent.find(folder_name)[0]
    folder.create_folder("Types")
    types = folder.find("Types")[0]
    objects = []
    for name, kind in DUTS:
        dut = types.create_dut(names[name.lower()], kind)
        extension = ".struct" if kind == DutType.Structure else ".enum"
        set_source(dut, os.path.join(SOURCE, "Types", name + extension), names)
        objects.append(dut)

    block = folder.create_function_block(names[BLOCK.lower()])
    set_source(block, os.path.join(SOURCE, BLOCK + ".fb.st"), names, "END_FUNCTION_BLOCK")
    methods = os.path.join(SOURCE, BLOCK + ".fb.st^")
    for filename in sorted(os.listdir(methods)):
        if not filename.endswith(".meth.st"):
            continue
        name = filename[:-len(".meth.st")]
        method = block.create_method(name)
        set_source(method, os.path.join(methods, filename), names, "END_METHOD")
    objects.append(block)
    return objects


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prefix", help="Project prefix for the exported FB and DUT names")
    args = parser.parse_args(sys.argv[1:])
    prefix = ""
    if args.prefix is not None:
        if not re.match(r"^[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)*\Z", args.prefix):
            parser.error("--prefix must start with a letter and use only letters, digits, and single internal underscores")
        prefix = args.prefix + "_"

    if projects.primary is not None:
        raise RuntimeError("Run the export in a CODESYS session with no open project.")
    project_path = os.path.join(tempfile.gettempdir(), "AxisControl-" + uuid.uuid4().hex + ".project")
    project = projects.create(project_path)
    export_path = os.path.join(ROOT, "dist", prefix + "AxisControl.xml")
    if not os.path.isdir(os.path.dirname(export_path)):
        os.makedirs(os.path.dirname(export_path))
    project.export_xml(create_objects(project, prefix), path=export_path, recursive=True,
                       export_folder_structure=True, declarations_as_plaintext=True)
    print("Exported " + export_path)


if __name__ == "__main__":
    main()
