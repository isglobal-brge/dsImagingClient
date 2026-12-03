"""Manager-only fixture preparation; reuse the external pinned harness read-only."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
parser = argparse.ArgumentParser()
parser.add_argument("--harness", type=Path, required=True)
parser.add_argument("--server", type=Path, required=True)
parser.add_argument("--manager", type=Path, required=True)
parser.add_argument("--output", type=Path, required=True)
parser.add_argument("--cache-root", type=Path, action="append", default=[])
args = parser.parse_args()
pins = {
    "fixtures/public-samples.json": "20981407fa050116a320ffc80685494766a0236e2771437a35f4078a6a3105fb",
    "fixtures/download_samples.py": "842b09e27dc0431450fdfcbccc412e046decf11264b588b91078ab0e596137d7",
    "admin/prepare-store.py": "5fd2654cc95e9eab42c8d71992c02cd3e7d0b75ef0e55c760ba7f7d4e147358c",
}
for name, expected in pins.items():
    if hashlib.sha256((args.harness / name).read_bytes()).hexdigest() != expected:
        raise ValueError("External sample harness differs from the reviewed pin: " + name)
args.output.mkdir(parents=True, exist_ok=True)
command = [sys.executable, str(args.harness / "fixtures/download_samples.py"),
           "--output", str(args.output / "samples")]
for root in args.cache_root:
    command.extend(["--cache-root", str(root)])
subprocess.run(command, check=True, timeout=850, env={**os.environ, "PYTHONDONTWRITEBYTECODE": "1"})
sys.path[:0] = [str(args.harness / "fixtures"), str(args.manager / "src"),
               str(args.server / "inst/python")]
spec = importlib.util.spec_from_file_location("public_converter", args.harness / "admin/prepare-store.py")
converter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(converter)
from dsimaging_admin.collection import CollectionStore
import SimpleITK as sitk

manifest = converter.read_manifest(args.harness / "fixtures/public-samples.json")
rights = {
    "LCTSC": {"doi": "10.7937/K9/TCIA.2017.3r3fvz08", "licence": "CC BY 3.0"},
    "NSCLC-Radiomics": {"doi": "10.7937/K9/TCIA.2015.PF0M9REI", "licence": "CC BY-NC 3.0"},
    "Pediatric-CT-SEG": {"doi": "10.7937/TCIA.X0H0-1706", "licence": "CC BY 4.0"},
}
registrations = {}
for site in ("site-a", "site-b"):
    destination = args.output / site
    if destination.exists():
        raise ValueError("Use a fresh output directory; refusing to replace a released site")
    destination.mkdir()
    store = CollectionStore({"backend": "filesystem", "root": str(destination / "store")})
    store.create_collection("public.images", project="imaging")
    cases = [case for case in manifest["cases"] if case["site"] == site]
    assets = []
    receipts = []
    with tempfile.TemporaryDirectory(dir=destination, prefix="conversion-") as temporary:
        source = Path(temporary)
        converter.new_store(source)
        for case in cases:
            archives = {key: converter.locate_archive(asset, args.output / "samples", args.cache_root)
                        for key, asset in case["assets"].items()}
            receipt = converter.convert_public(case, archives, source)
            patient = case["patient_id"]
            mask_path = source / "source/masks" / (patient + "_mask.nii.gz")
            if case["collection"] == "LCTSC":
                # Both reviewed lung ROIs from the same pinned RTSTRUCT form the
                # reference for the whole-lung threshold demonstration.
                right = sitk.ReadImage(str(mask_path))
                converter.convert_public({**case, "roi": "Lung_L"}, archives, source)
                left = sitk.ReadImage(str(mask_path))
                sitk.WriteImage(sitk.Cast((right > 0) | (left > 0), sitk.sitkUInt8), str(mask_path))
                receipt["roi"] = ["Lung_R", "Lung_L"]
                receipt["mask_sha256"] = converter.sha256_file(mask_path)
            receipts.append(receipt)
            image_id = "image-" + patient
            provenance = {**rights[case["collection"]], "conversion": receipt}
            assets.extend([
                {"asset_id": image_id, "patient_id": patient, "kind": "nifti", "role": "image",
                 "path": str(source / "source/images" / (patient + ".nii.gz")), "provenance": provenance},
                {"asset_id": "mask-" + patient, "patient_id": patient, "kind": "mask", "role": "annotation",
                 "path": str(mask_path), "provenance": {**provenance, "reference_assets": [image_id]}},
            ])
        store.finalize("public.images", assets, "public-articles-v1", expected_revision=None)
    settings = store.resource_settings("public.images", target="opal", resource_name="images")
    converter.write_csv(destination / "clinical.csv", [
        {"patient_id": case["patient_id"], "source_collection": case["collection"]} for case in cases
    ])
    (destination / "provenance.json").write_text(json.dumps(receipts, indent=2) + "\n")
    registrations[site.replace("-", "_")] = {
        "settings": settings, "clinical": str(destination / "clinical.csv")
    }
(args.output / "registration.json").write_text(json.dumps(registrations, indent=2) + "\n")
(args.output / "source-pins.json").write_text(json.dumps(pins, indent=2) + "\n")
print(json.dumps({"sites": len(registrations), "distinct_public_patients": len(manifest["cases"]),
                  "synthetic_patients": 0}))
