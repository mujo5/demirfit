import XCTest
@testable import DemirFitCore

final class DemirFitCoreTests: XCTestCase {
    func testCatalogLoadsAllResourcesAndCrossReferences() {
        let catalog = CatalogRepository.shared
        XCTAssertEqual(catalog.equipment.count, 30)
        XCTAssertEqual(catalog.exercises.count, 40)
        XCTAssertEqual(catalog.gyms.count, 4)
        XCTAssertEqual(catalog.programs.count, 4)
        XCTAssertEqual(catalog.warmups.count, 4)
        XCTAssertEqual(catalog.cooldowns.count, 3)

        XCTAssertNotNil(catalog.gymById["berlika-meram"])
        XCTAssertTrue(catalog.gymById["berlika-meram"]!.closedDays.contains("Pazartesi"))

        for ex in catalog.exercises {
            XCTAssertNotNil(catalog.equipmentById[ex.equipmentId], "Eksik ekipman: \(ex.equipmentId)")
            for alt in ex.alternatives {
                XCTAssertNotNil(catalog.exerciseById[alt.exerciseId], "Eksik alternatif: \(alt.exerciseId)")
            }
            XCTAssertFalse(ex.machineSetup.seatHeight.isEmpty)
            XCTAssertGreaterThanOrEqual(ex.commonMistakes.count, 3)
        }
    }

    func testBerlikaProgramGeneratorUsesOnlyAvailableEquipment() {
        let catalog = CatalogRepository.shared
        let berlika = catalog.gymById["berlika-meram"]!
        let allowed = Set(berlika.availableEquipmentIds)
        let program = ProgramGeneratorEngine.generateProgram(
            for: berlika,
            daysPerWeek: 4,
            goal: .hypertrophy,
            includeCardio: true,
            catalog: catalog
        )

        XCTAssertEqual(program.days.count, 4)
        for day in program.days {
            XCTAssertFalse(day.name.contains("Pazartesi"), "Kapalı gün planlanmamalı: \(day.name)")
            for pe in day.exercises {
                let ex = catalog.exerciseById[pe.exerciseId]!
                XCTAssertTrue(allowed.contains(ex.equipmentId), "Uyumsuz alet: \(ex.equipmentId)")
            }
        }
    }

    func testEpley1RMAndBarbellPlates() {
        XCTAssertEqual(ProgressiveOverloadEngine.estimated1RM(weightKg: 100, reps: 5), 116.7, accuracy: 0.1)
        let breakdown = ProgressiveOverloadEngine.calculateBarbellPlates(targetKg: 100, barKg: 20)
        XCTAssertEqual(breakdown.plates, [
            PlateAllocation(plateKg: 25, countPerSide: 1),
            PlateAllocation(plateKg: 15, countPerSide: 1)
        ])
    }
}
