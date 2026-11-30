"""Run in CODESYS Scripting to regenerate AxisControl.export from src/."""

from __future__ import print_function

import io
import os
import tempfile
import uuid

from scriptengine import DutType, projects


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "src")
IMPLEMENTATION = "// IMPLEMENTATION"


def read_source(path):
    with io.open(path, encoding="utf-8") as source:
        return source.read()


def set_source(obj, path):
    declaration, separator, body = read_source(path).partition(IMPLEMENTATION)
    obj.textual_declaration.replace(declaration.strip())
    if separator:
        obj.textual_implementation.replace(body.strip())


def create_objects(parent):
    objects = []
    for filename in sorted(os.listdir(SOURCE)):
        name, extension = os.path.splitext(filename)
        if extension != ".st" or not name.startswith(("E_", "ST_")):
            continue
        kind = DutType.Enumeration if name.startswith("E_") else DutType.Structure
        dut = parent.create_dut(name, kind)
        set_source(dut, os.path.join(SOURCE, filename))
        objects.append(dut)

    block = parent.create_function_block("FB_AxisControl")
    set_source(block, os.path.join(SOURCE, "FB_AxisControl.st"))
    methods = os.path.join(SOURCE, "FB_AxisControl")
    for filename in sorted(os.listdir(methods)):
        name, extension = os.path.splitext(filename)
        if extension != ".st":
            continue
        method = block.create_method(name)
        set_source(method, os.path.join(methods, filename))
    objects.append(block)
    return objects


def main():
    if projects.primary is not None:
        raise RuntimeError("Run the export in a CODESYS session with no open project.")
    project_path = os.path.join(tempfile.gettempdir(), "AxisControl-" + uuid.uuid4().hex + ".project")
    project = projects.create(project_path)
    export_path = os.path.join(ROOT, "AxisControl.export")
    project.export_native(create_objects(project), export_path, recursive=True)
    print("Exported " + export_path)


if __name__ == "__main__":
    main()
