@main
struct ReleaseCheckerTests {
    static func main() {
        precondition(ReleaseChecker.isNewer("v1.8.0", than: "1.7.0"))
        precondition(ReleaseChecker.isNewer("1.7.1", than: "1.7.0"))
        precondition(ReleaseChecker.isNewer("1.7.10", than: "1.7.9"))
        precondition(!ReleaseChecker.isNewer("1.7.0", than: "1.7.0"))
        precondition(!ReleaseChecker.isNewer("1.6.9", than: "1.7.0"))
        precondition(!ReleaseChecker.isNewer("vNext", than: "1.7.0"))
        precondition(!ReleaseChecker.isNewer("1.8", than: "1.7.0"))

        print("Release checker version tests passed")
    }
}
