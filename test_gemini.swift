import Foundation

let apiKey = "YOUR_GEMINI_API_KEY_HERE" // The script will use the placeholder if not changed

if apiKey == "YOUR_GEMINI_API_KEY_HERE" {
    print("ERROR: You are still using the placeholder 'YOUR_GEMINI_API_KEY_HERE' in the script.")
    print("Please update your Secrets.swift file with your real key from Google AI Studio.")
    exit(1)
}

let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?key=\(apiKey)")!
print("Testing Gemini API Key validation...")

let semaphore = DispatchSemaphore(value: 0)

let task = URLSession.shared.dataTask(with: url) { data, response, error in
    defer { semaphore.signal() }
    
    if let error = error {
        print("Network Error: \(error.localizedDescription)")
        return
    }
    
    guard let httpResponse = response as? HTTPURLResponse else {
        print("Error: Invalid response type")
        return
    }
    
    print("HTTP Status Code: \(httpResponse.statusCode)")
    
    if let data = data, let str = String(data: data, encoding: .utf8) {
        print("\nRaw Response:")
        print(str)
    }
}

task.resume()
semaphore.wait()
