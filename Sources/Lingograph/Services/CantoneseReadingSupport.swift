import Foundation

public extension Lesson {
    func jyutpingReadings(for exercise: Exercise) -> [String] {
        guard language == .cantonese else { return [] }

        let answerTexts = Set((exercise.expectedAnswers + exercise.acceptableAnswers).map { $0.normalizedForReadingMatch })

        var readings: [String] = []
        for example in lessonSections.flatMap(\.examples) {
            let exampleMatches = answerTexts.contains(example.text.normalizedForReadingMatch)
            if exampleMatches, let reading = example.reading, !reading.isEmpty {
                readings.append(reading)
            }
        }

        for vocabulary in targetVocab {
            // A vocabulary item is a valid answer only if it matches the entire expected text.
            let termMatches = answerTexts.contains(vocabulary.term.normalizedForReadingMatch)
            let exampleMatches = answerTexts.contains(vocabulary.example.normalizedForReadingMatch)

            if termMatches, let reading = vocabulary.reading, !reading.isEmpty {
                readings.append(reading)
            }
            if exampleMatches, let exampleReading = vocabulary.exampleReading, !exampleReading.isEmpty {
                readings.append(exampleReading)
            }
        }

        return Array(Set(readings)).sorted()
    }

    func exercisePreparedForGrading(_ exercise: Exercise) -> Exercise {
        var prepared = exercise
        // Legacy reader questions have a Japanese marker but no explicit context field.
        if prepared.contextText == nil, let readings = learningPlan?.readings, !readings.isEmpty {
            if prepared.promptJa.contains("第1の") { prepared.contextText = readings.first?.text }
            else if prepared.promptJa.contains("第2の"), readings.count > 1 { prepared.contextText = readings[1].text }
        }
        let readings = jyutpingReadings(for: prepared)
        guard !readings.isEmpty, prepared.type != .dictation else { return prepared }

        let existing = Set(prepared.acceptableAnswers.map { $0.normalizedForReadingMatch })
        let additionalReadings = readings.filter { !existing.contains($0.normalizedForReadingMatch) }
        prepared.acceptableAnswers.append(contentsOf: additionalReadings)
        if !prepared.grading.checks.contains("Jyutping") {
            prepared.grading.checks.append("Jyutping")
        }
        return prepared
    }
}

private extension String {
    var normalizedForReadingMatch: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "。", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "、", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "?", with: "")
            .replacingOccurrences(of: "？", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "！", with: "")
            .lowercased()
    }
}
