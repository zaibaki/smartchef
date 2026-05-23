import Foundation

struct QAEntry: Identifiable, Equatable {
    var id = UUID()
    var question: String
    var answer: String = ""
    var isStreaming: Bool = false
}
