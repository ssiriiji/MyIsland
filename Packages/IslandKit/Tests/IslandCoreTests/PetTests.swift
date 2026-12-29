import IslandCore
import Testing

@Test(arguments: Pet.allCases) func petsAreDrawnInFull(pet: Pet) {
    for pose in [Pet.Pose.leftStep, .rightStep, .asleep] {
        let pixels = pet.pixels(pose)
        #expect(pixels.count == Pet.rows)
        #expect(pixels.allSatisfy { $0.count == Pet.columns })
    }
    #expect(pet.pixels(.leftStep) != pet.pixels(.rightStep))
    #expect(pet.pixels(.asleep) != pet.pixels(.leftStep))
}

@Test func eachJobKeepsItsPet() {
    var house = PetHouse()
    house.update(["a", "b"])
    let (a, b) = (house["a"], house["b"])
    #expect(a != b)
    house.update(["c", "b", "a"])
    #expect(house["a"] == a && house["b"] == b)
    #expect(![a, b].contains(house["c"]))
    // A pet is free again when its job is gone.
    house.update(["b", "c", "d"])
    #expect(house["d"] == a)
}

@Test func moreJobsThanPetsShare() {
    var house = PetHouse()
    let ids = (0..<Pet.allCases.count * 2).map(String.init)
    house.update(ids)
    #expect(Dictionary(grouping: ids) { house[$0] }.values.allSatisfy { $0.count == 2 })
}
