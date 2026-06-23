import Foundation
import UIKit

struct QAEntry: Identifiable, Equatable {
    let id: UUID
    let question: String
    let questionImage: UIImage?
    var answer: String
    var isStreaming: Bool

    init(id: UUID = UUID(), question: String, questionImage: UIImage? = nil, answer: String, isStreaming: Bool = false) {
        self.id = id
        self.question = question
        self.questionImage = questionImage
        self.answer = answer
        self.isStreaming = isStreaming
    }

    static func == (lhs: QAEntry, rhs: QAEntry) -> Bool {
        lhs.id == rhs.id && lhs.answer == rhs.answer && lhs.isStreaming == rhs.isStreaming
    }
}
