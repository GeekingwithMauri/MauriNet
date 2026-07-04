![Swift](https://github.com/GeekingwithMauri/MauriNet/workflows/Swift/badge.svg?branch=main)
[![GitHub license](https://img.shields.io/github/license/GeekingwithMauri/MauriNet?style=flat-square)](https://github.com/GeekingwithMauri/MauriNet/blob/main/LICENSE)
[![Twitter](https://img.shields.io/twitter/url?url=https%3A%2F%2Ftwitter.com%2FChirino89M)](https://twitter.com/intent/tweet?text=Wow:&url=https%3A%2F%2Fgithub.com%2Fmchirino89%2FMauriNet)

# [MauriNet](https://github.com/GeekingwithMauri/MauriNet)

Thin layer for standard network handling, with **async/await as a first class citizen**.

- ✅ Vanilla async/await wrappers for CRUD network operations (`create` / `read` / `update` / `delete`)
- ✅ async/await download and upload APIs
- ✅ Type-safe `Decodable` requests out of the box
- ✅ Cooperative cancellation: cancelling the surrounding `Task` cancels the network request
- ✅ Swift 6 language mode with audited `Sendable` conformances
- ✅ Endpoint/URL assembling helpers
- ✅ Legacy completion handler support (`RequestManager`)
- ✅ 100% `URLSession` under the hood. Zero third-party dependencies
- ✅ Fully unit tested

## Requirements

- Swift 6.0+ (Xcode 16+)
- iOS 17+ / macOS 14+ / tvOS 17+ / watchOS 10+

## Installation

### Swift Package Manager

In Xcode: _File ▸ Add Package Dependencies..._ and paste

```
https://github.com/GeekingwithMauri/MauriNet
```

Or declare it directly in your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/GeekingwithMauri/MauriNet", branch: "main")
],
targets: [
    .target(name: "YourTarget", dependencies: ["MauriNet"])
]
```

## Usage

### CRUD operations with async/await

`AsyncRequestManager` is the modern entry point of the library. Its CRUD conveniences take any `URLRequest` and stamp the appropriate HTTP verb on it for you:

```swift
import MauriNet

let manager = AsyncRequestManager()
let postsRequest = URLRequest(url: URL(validURL: "https://example.com/api/posts"))

// Create (POST)
let creationReply = try await manager.create(postsRequest, payload: encodedNewPost)

// Read (GET)
let retrievedData = try await manager.read(postsRequest)

// Update (PUT by default, PATCH on demand)
let updateReply = try await manager.update(postsRequest, payload: encodedAmendedPost)
let patchReply = try await manager.update(postsRequest, payload: encodedDelta, method: .patch)

// Delete (DELETE)
try await manager.delete(postsRequest)
```

Any failure throws a strongly typed `NetworkError`, mapped from the reply's HTTP status code:

```swift
do {
    let retrievedData = try await manager.read(postsRequest)
} catch let error as NetworkError {
    switch error {
    case .notFound:
        // 404: handle the missing resource
    case .unauthorized:
        // 401: refresh credentials
    default:
        print(error.localizedDescription)
    }
}
```

### Decodable requests

Skip the manual decoding dance. Declare your model as the return type and let the manager handle the rest:

```swift
struct Post: Decodable {
    let id: Int
    let title: String
}

let posts: [Post] = try await manager.request(postsRequest)
```

A custom-configured `JSONDecoder` can be passed as a second argument when needed:

```swift
let decoder = JSONDecoder()
decoder.keyDecodingStrategy = .convertFromSnakeCase

let posts: [Post] = try await manager.request(postsRequest, decoder: decoder)
```

### Downloads

```swift
let resourceRequest = URLRequest(url: URL(validURL: "https://example.com/resource.zip"))
let localFile = try await manager.download(resourceRequest)
// localFile points to the app's temporary directory: move it to a
// permanent location (or consume it) at your earliest convenience
```

### Uploads

```swift
var uploadRequest = URLRequest(url: URL(validURL: "https://example.com/avatar"))
uploadRequest.httpMethod = HTTPMethod.post.value

let serverReply = try await manager.upload(uploadRequest, from: avatarData)
```

### Assembling endpoints

`APIEndpoint` and `EndpointBuilder` remove the string concatenation boilerplate when building requests:

```swift
let githubEndpoint = APIEndpoint(host: "api.github.com")
let builder = EndpointBuilder(endpointSetup: githubEndpoint)

// https://api.github.com/events?page=2
let eventsRequest = builder.assembleRequest(path: "events", queryParameters: ["page": "2"])
let events: [Event] = try await AsyncRequestManager().request(eventsRequest)
```

### Legacy completion handlers

The original closure-based API remains available for codebases that haven't migrated to Swift concurrency yet:

```swift
let sessionManager = RequestManager()

sessionManager.request(eventsRequest) { result in
    switch result {
    case .success(let data):
        // do whatever you wish with the retrieved data
    case .failure(let error):
        // handle the strongly typed NetworkError
    }
}
```

### Testability

Both `AsyncRequestManager` and `RequestManager` are backed by the `URLSessionable` protocol (which `URLSession` already conforms to). Inject your own conforming double to unit test your networking layer without hitting the actual network:

```swift
struct StubbedSession: URLSessionable {
    func retrieveData(for request: URLRequest) async throws -> (Data, URLResponse) {
        // return canned data + response
    }

    func downloadFile(for request: URLRequest) async throws -> (URL, URLResponse) {
        // return canned file location + response
    }

    func upload(_ payload: Data, for request: URLRequest) async throws -> (Data, URLResponse) {
        // return canned server reply + response
    }
}

let testableManager = AsyncRequestManager(session: StubbedSession())
```

# Documentation 🔎📜

All public signatures are fully documented. Reference documentation was generated with [Jazzy](https://github.com/realm/jazzy) as explained in [this article](https://geekingwithmauri.com/swift/documentation-in-practice.html) and can be found [here](https://geekingwithmauri.github.io/MauriNet/)
