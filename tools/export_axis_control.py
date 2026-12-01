"""Run in CODESYS Scripting to regenerate AxisControl.export from src/."""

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
SOURCE = os.path.join(ROOT, "src")
IMPLEMENTATION = "// IMPLEMENTATION"
BLOCK = "AxisCtrl"
DUTS = (
    ("AxisActual", DutType.Structure),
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


def set_source(obj, path, names):
    source = read_source(path)
    source = IDENTIFIER.sub(lambda match: names.get(match.group(0).lower(), match.group(0)), source)
    declaration, separator, body = source.partition(IMPLEMENTATION)
    obj.textual_declaration.replace(declaration.strip())
    if separator:
        obj.textual_implementation.replace(body.strip())


def create_objects(parent, prefix):
    type_names = [name for name, _ in DUTS] + [BLOCK]
    names = {name.lower(): prefix + name for name in type_names}
    objects = []
    for name, kind in DUTS:
        dut = parent.create_dut(names[name.lower()], kind)
        set_source(dut, os.path.join(SOURCE, name + ".st"), names)
        objects.append(dut)

    block = parent.create_function_block(names[BLOCK.lower()])
    set_source(block, os.path.join(SOURCE, BLOCK + ".st"), names)
    methods = os.path.join(SOURCE, BLOCK)
    for filename in sorted(os.listdir(methods)):
        name, extension = os.path.splitext(filename)
        if extension != ".st":
            continue
        method = block.create_method(name)
        set_source(method, os.path.join(methods, filename), names)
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
    export_path = os.path.join(ROOT, prefix + "AxisControl.export")
    project.export_native(create_objects(project, prefix), export_path, recursive=True)
    print("Exported " + export_path)


if __name__ == "__main__":
    main()
