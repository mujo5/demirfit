#!/usr/bin/env python3
import json
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent / "shared" / "data"

VALID_MUSCLES = {
    "chest",
    "upper_chest",
    "lats",
    "upper_back",
    "front_delts",
    "side_delts",
    "rear_delts",
    "biceps",
    "triceps",
    "forearms",
    "quads",
    "hamstrings",
    "glutes",
    "calves",
    "abs",
    "obliques",
    "lower_back",
}

def load_json(name: str):
    path = BASE / name
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)

def main() -> int:
    errors: list[str] = []

    equipment = load_json("equipment.json")
    exercises = load_json("exercises.json")
    programs = load_json("programs.json")
    wc = load_json("warmups_cooldowns.json")
    gyms = load_json("gyms.json")

    eq_ids = {item["id"] for item in equipment}
    ex_ids = {item["id"] for item in exercises}
    gym_ids = {item["id"] for item in gyms}
    warmup_ids = {item["id"] for item in wc["warmups"]}
    cooldown_ids = {item["id"] for item in wc["cooldowns"]}

    if len(eq_ids) != len(equipment):
        errors.append("Duplicate equipment IDs found.")
    if len(ex_ids) != len(exercises):
        errors.append("Duplicate exercise IDs found.")
    if len(gym_ids) != len(gyms):
        errors.append("Duplicate gym IDs found.")

    home_eq_ids = {item["id"] for item in equipment if item.get("inHomeMinimal")}

    for ex in exercises:
        eid = ex["id"]
        if ex["equipmentId"] not in eq_ids:
            errors.append(f"[{eid}] unknown equipmentId: {ex['equipmentId']}")
        for seq in ex.get("secondaryEquipmentIds", []):
            if seq not in eq_ids:
                errors.append(f"[{eid}] unknown secondaryEquipmentId: {seq}")
        for m in ex.get("primaryMuscles", []) + ex.get("secondaryMuscles", []):
            if m not in VALID_MUSCLES:
                errors.append(f"[{eid}] unknown muscle id: {m}")
        if not ex.get("primaryMuscles"):
            errors.append(f"[{eid}] missing primaryMuscles")
        if len(ex.get("commonMistakes", [])) < 3:
            errors.append(f"[{eid}] needs at least 3 commonMistakes")
        if len(ex.get("alternatives", [])) < 2:
            errors.append(f"[{eid}] needs at least 2 alternatives")
        setup = ex.get("machineSetup", {})
        for key in ("seatHeight", "pinAndWeight", "gripAndStance", "bodyPosition", "safetyCheck"):
            if not setup.get(key):
                errors.append(f"[{eid}] missing machineSetup.{key}")
        for alt in ex.get("alternatives", []):
            aid = alt["exerciseId"]
            if aid not in ex_ids:
                errors.append(f"[{eid}] unknown alternative exerciseId: {aid}")
            elif aid == eid:
                errors.append(f"[{eid}] cannot reference itself as alternative")

    for gym in gyms:
        gid = gym["id"]
        for field in ("verifiedEquipmentIds", "unverifiedEquipmentIds", "availableEquipmentIds"):
            for eid in gym.get(field, []):
                if eid not in eq_ids:
                    errors.append(f"[gym:{gid}] unknown {field} id: {eid}")

    for prog in programs:
        pid = prog["id"]
        for day in prog["days"]:
            did = day["id"]
            if day["warmupId"] not in warmup_ids:
                errors.append(f"[{pid}/{did}] unknown warmupId: {day['warmupId']}")
            if day["cooldownId"] not in cooldown_ids:
                errors.append(f"[{pid}/{did}] unknown cooldownId: {day['cooldownId']}")
            for entry in day["exercises"]:
                if entry["exerciseId"] not in ex_ids:
                    errors.append(f"[{pid}/{did}] unknown exerciseId: {entry['exerciseId']}")
                if pid == "home-minimal-3d":
                    ex = next((e for e in exercises if e["id"] == entry["exerciseId"]), None)
                    if ex and ex["equipmentId"] not in home_eq_ids:
                        errors.append(
                            f"[{pid}/{did}] exercise {ex['id']} uses non-home equipment {ex['equipmentId']}"
                        )

    used_eq_ids = {ex["equipmentId"] for ex in exercises}
    unused_eq = sorted(eq_ids - used_eq_ids)
    if unused_eq:
        errors.append(f"Equipment without any primary exercise: {unused_eq}")

    covered_primary_muscles = {m for ex in exercises for m in ex.get("primaryMuscles", [])}
    missing_muscles = sorted(VALID_MUSCLES - covered_primary_muscles)
    if missing_muscles:
        errors.append(f"Muscles without any primary exercise: {missing_muscles}")

    print(
        f"Catalog summary: {len(equipment)} equipment ({len(used_eq_ids)}/{len(equipment)} used), "
        f"{len(exercises)} exercises ({len(covered_primary_muscles)}/{len(VALID_MUSCLES)} muscles), "
        f"{len(gyms)} gyms, {len(programs)} programs, {len(wc['warmups'])} warmups, {len(wc['cooldowns'])} cooldowns."
    )
    if errors:
        print(f"VALIDATION FAILED ({len(errors)} errors):")
        for e in errors:
            print("  -", e)
        return 1

    print("VALIDATION PASSED: 0 errors.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
