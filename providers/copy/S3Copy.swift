import Foundation

extension S3 {
    // Only single-part, full-object CRC32C on a versioned, qualified route.
    func copyPart(_ from: String, to: String, version: String,
                  policy: ([String]) throws -> String) throws -> String {
        let store = try UploadStore(directory)
        let intent = try CopyIntent(profile, from, to, version)
        try require(version != "null")
        // Check the grant that signs each request, including every history page.
        let client = S3(profile: profile, directory: directory, borrowGrant: {
            try store.checkpoint()
            let grant = try borrowGrant()
            guard let route = grant.copyProfile, grant.read, grant.list, grant.write, grant.resume,
                  profile.versioned, profile.conditional, profile.count > 0,
                  try CopyIntent(route, from, to, version) == intent else { throw S3Error.denied }
            return grant
        }, clock: clock)
        func inspect(_ key: String, versionID: String? = nil) throws -> (ObjectStamp, CopyStamp)? {
            var query = [String: String]()
            query["versionId"] = versionID
            let reply = try client.request("HEAD", key, query: query, fields: ["x-amz-checksum-mode": "ENABLED"])
            if reply.status == 404 && reply.headers["x-amz-delete-marker"] == nil { return nil }
            let stamp = try ObjectStamp(reply, versioned: true)
            guard let id = stamp.version, let crc = reply.headers["x-amz-checksum-crc32c"],
                  let data = Data(base64Encoded: crc), data.count == 4, data.base64EncodedString() == crc,
                  reply.headers["x-amz-checksum-type"] == "FULL_OBJECT" else { throw S3Error.held }
            return (stamp, CopyStamp(bytes: stamp.size, crc: crc, revision: Data(id.utf8)))
        }
        return try store.exclusive {
            _ = try client.credentials()
            var job = try CopyJob.load(store, intent) {
                guard let (_, source) = try inspect(from, versionID: version) else { throw S3Error.conflict }
                try require(source.bytes > 0 && source.bytes <= min(profile.maximum, 5 << 30))
                return source
            }
            let revision = digest(intent.revision)
            func reconcile() throws -> Bool {
                _ = try client.credentials()
                let current = try inspect(to)
                try client.history(to, expected: current?.0.version)
                let owned = current?.0.operation == job.operation.uuidString && current?.0.revision == revision
                _ = try client.credentials()
                return try job.reconcile(current?.1, owned: owned, store: store, policy: policy)
            }
            if try reconcile() { return "verified" }
            guard let (stamp, source) = try inspect(from, versionID: version), source == job.source
            else { throw S3Error.conflict }
            job.phase = .pending
            try job.save(store)
            _ = try client.credentials()
            let fields = ["x-amz-meta-operation": job.operation.uuidString, "x-amz-meta-revision": revision,
                          "x-amz-checksum-algorithm": "CRC32C", "x-amz-checksum-type": "FULL_OBJECT"]
            let initXML = try client.request("POST", to, query: ["uploads": ""], fields: fields)
                .ok().xml("InitiateMultipartUploadResult")
            try require(try initXML.value("Bucket") == profile.bucket)
            try require(try initXML.value("Key").utf8.elementsEqual(to.utf8))
            let session = try initXML.value("UploadId")
            job.session = session
            try job.save(store)
            let path = from.components(separatedBy: "/").map(encoded).joined(separator: "/")
            let copy = "/\(profile.bucket)/\(path)?versionId=" + encoded(version)
            _ = try client.credentials()
            let part = try client.request("PUT", to, query: ["partNumber": "1", "uploadId": session],
                                   fields: ["x-amz-copy-source": copy, "x-amz-copy-source-if-match": stamp.tag])
                .ok().xml("CopyPartResult")
            let tag = try escape(part.value("ETag"))
            try require(try part.value("ChecksumCRC32C") == source.crc)
            let xml = "<CompleteMultipartUpload><Part><PartNumber>1</PartNumber><ETag>\(tag)</ETag>" +
                "<ChecksumCRC32C>\(source.crc)</ChecksumCRC32C></Part></CompleteMultipartUpload>"
            try client.history(to, expected: nil)
            _ = try client.credentials()
            let reply = try client.request("POST", to, query: ["uploadId": session],
                fields: ["If-None-Match": "*", "Content-Type": "application/xml",
                         "x-amz-checksum-type": "FULL_OBJECT", "x-amz-checksum-crc32c": source.crc],
                data: Data(xml.utf8))
            observe("response")
            let result = try reply.ok().xml("CompleteMultipartUploadResult")
            try require(try result.value("Bucket") == profile.bucket)
            try require(try result.value("Key").utf8.elementsEqual(to.utf8))
            guard let id = reply.headers["x-amz-version-id"], !id.isEmpty, id != "null"
            else { throw S3Error.held }
            job.result = Data(id.utf8)
            try job.save(store)
            try require(try reconcile())
            return "verified"
        }
    }
}
