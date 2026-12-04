import Foundation

@main
struct ConnectionImportersTests {
    static func main() {
        testOpenSSH()
        testWinSCP()
        print("Connection importer tests passed")
    }

    private static func testOpenSSH() {
        let parsed = OpenSSHConfigImporter.parse(contents: """
        User default-user
        Host production prod-alias
            HostName prod.example.com
            User deploy
            Port 2222
            IdentityFile "~/.ssh/prod key"
        Host *
            User wildcard-user
        Host staging
            HostName staging.example.com
        Match user nobody
            HostName ignored.example.com
        """)

        precondition(parsed.records.count == 3, "OpenSSH records: \(parsed.records)")
        let production = parsed.records.first { $0.name == "production" }!
        precondition(production.host == "prod.example.com")
        precondition(production.port == 2222)
        precondition(production.username == "default-user")
        precondition(production.identityFile == "~/.ssh/prod key")
        let alias = parsed.records.first { $0.name == "prod-alias" }!
        precondition(alias.host == production.host)
        let staging = parsed.records.first { $0.name == "staging" }!
        precondition(staging.host == "staging.example.com")
        precondition(staging.port == nil)
        precondition(staging.username == "default-user")
        precondition(parsed.records.allSatisfy { $0.groupName == "OpenSSH" })

        let patternedIdentity = OpenSSHConfigImporter.parse(contents: """
        Host wildcard-key
            IdentityFile ~/.ssh/id_%h
        """).records.first
        precondition(patternedIdentity?.identityFile == nil)
    }

    private static func testWinSCP() {
        let parsed = WinSCPImporter.parse(contents: """
        [Sessions\\Hosting\\Prod%20SFTP]
        HostName=prod.example.com
        PortNumber=2222
        UserName=deploy
        FSProtocol=0
        PublicKeyFile="/Users/test/.ssh/prod.ppk"
        Password=encrypted-password

        [Sessions\\Legacy FTP]
        HostName=ftp.example.com
        FSProtocol=2
        FtpEncryption=1

        [Sessions\\Windows SCP]
        HostName=scp.example.com
        FSProtocol=1
        PublicKeyFile=C:\\Users\\test\\.ssh\\key.ppk

        [Sessions\\Default Settings]
        HostName=default.example.com
        FSProtocol=0
        """)

        precondition(parsed.records.count == 3)
        let sftp = parsed.records.first { $0.name == "Prod SFTP" }!
        precondition(sftp.groupName == "WinSCP / Hosting")
        precondition(sftp.host == "prod.example.com")
        precondition(sftp.port == 2222)
        precondition(sftp.username == "deploy")
        precondition(sftp.protocolType == "sftp")
        precondition(sftp.identityFile == "/Users/test/.ssh/prod.ppk")
        precondition(sftp.notes?.contains(".ppk") == true)
        let ftp = parsed.records.first { $0.name == "Legacy FTP" }!
        precondition(ftp.protocolType == "ftpes")
        precondition(ftp.groupName == "WinSCP")
        let scp = parsed.records.first { $0.name == "Windows SCP" }!
        precondition(scp.protocolType == "ssh")
        precondition(scp.identityFile == nil)
        precondition(scp.notes?.contains("esta Mac") == true)
    }
}
