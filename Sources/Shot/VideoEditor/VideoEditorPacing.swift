enum VideoEditorPacing {
    static let thumbnailRequestsSettle: Duration = .milliseconds(150)
    static let compositeRebuildSettle: Duration = .milliseconds(120)
    static let sizeEstimateSettle: Duration = .milliseconds(250)
    static let thumbnailPublishInterval: Duration = .milliseconds(100)
}
