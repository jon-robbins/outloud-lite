import Foundation

/// The cleanup models Outloud runs itself on the Mac (ADR 0043): Qwen3 in 4-bit MLX conversions
/// of `mlx-community`, Apache-2.0. Sizes and hashes come from the hub's tree API at the pinned
/// revision. The README, `.gitattributes` and the safetensors index are left out: the loader
/// reads none of them.
enum CleanupCatalog {
    private static let attribution =
        "Qwen3 by Alibaba Cloud (Apache-2.0) · MLX conversion by mlx-community"

    private static func qwen(
        _ size: String, repository: String, revision: String, files: [ModelFile]
    ) -> ModelDescriptor {
        ModelDescriptor(
            id: "cleanup-" + repository.split(separator: "/").last!.lowercased(),
            displayName: "Qwen3 \(size)", repository: repository, revision: revision,
            files: files, languages: ["multilingual"], attribution: attribution,
            kind: .cleanup)
    }

    static let qwen3_0_6B = qwen(
        "0.6B", repository: "mlx-community/Qwen3-0.6B-4bit",
        revision: "73e3e38d981303bc594367cd910ea6eb48349da8",
        files: [
            .git("added_tokens.json", size: 707, blob: "b54f9135e44c1e81047e8d05cb027af8bc039eed"),
            .git("config.json", size: 937, blob: "6c974b02334f2f5f68de4cb2796ee4fe80bfc712"),
            .git("merges.txt", size: 1_671_853, blob: "31349551d90c7606f325fe0f11bbb8bd5fa0d7c7"),
            .lfs(
                "model.safetensors", size: 335_450_584,
                sha256: "392e8d466d56100ada00eb82031fb854297fc9e389b7d303eba3af114e87bce2"),
            .git(
                "special_tokens_map.json", size: 613,
                blob: "ac23c0aaa2434523c494330aeb79c58395378103"),
            .lfs(
                "tokenizer.json", size: 11_422_654,
                sha256: "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4"),
            .git(
                "tokenizer_config.json", size: 9706,
                blob: "7345216a0785dc7086e8c245b2a9d3896ce2b756"),
            .git("vocab.json", size: 2_776_833, blob: "4783fe10ac3adce15ac8f358ef5462739852c569"),
        ])

    static let qwen3_1_7B = qwen(
        "1.7B", repository: "mlx-community/Qwen3-1.7B-4bit",
        revision: "3b1b1768f8f8cf8351c712464f906e86c2b8269e",
        files: [
            .git("added_tokens.json", size: 707, blob: "b54f9135e44c1e81047e8d05cb027af8bc039eed"),
            .git("config.json", size: 937, blob: "0a78ffc3980b062021a450199988d0ed8537239d"),
            .git("merges.txt", size: 1_671_853, blob: "31349551d90c7606f325fe0f11bbb8bd5fa0d7c7"),
            .lfs(
                "model.safetensors", size: 968_080_210,
                sha256: "0e86d9677e519323849eac1bc272caae88567a481ff188c431f70be543d9995f"),
            .git(
                "special_tokens_map.json", size: 613,
                blob: "ac23c0aaa2434523c494330aeb79c58395378103"),
            .lfs(
                "tokenizer.json", size: 11_422_654,
                sha256: "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4"),
            .git(
                "tokenizer_config.json", size: 9706,
                blob: "7345216a0785dc7086e8c245b2a9d3896ce2b756"),
            .git("vocab.json", size: 2_776_833, blob: "4783fe10ac3adce15ac8f358ef5462739852c569"),
        ])

    static let qwen3_4B = qwen(
        "4B", repository: "mlx-community/Qwen3-4B-4bit",
        revision: "4dcb3d101c2a062e5c1d4bb173588c54ea6c4d25",
        files: [
            .git("added_tokens.json", size: 707, blob: "b54f9135e44c1e81047e8d05cb027af8bc039eed"),
            .git("config.json", size: 937, blob: "032ad326a0daaaeeec00f2a585262acf5f692861"),
            .git("merges.txt", size: 1_671_853, blob: "31349551d90c7606f325fe0f11bbb8bd5fa0d7c7"),
            .lfs(
                "model.safetensors", size: 2_263_022_529,
                sha256: "e240c0bdc0ebb0681bf0da0f98d9719fd6ebe269a3633f81542c13e81345651d"),
            .git(
                "special_tokens_map.json", size: 613,
                blob: "ac23c0aaa2434523c494330aeb79c58395378103"),
            .lfs(
                "tokenizer.json", size: 11_422_654,
                sha256: "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4"),
            .git(
                "tokenizer_config.json", size: 9706,
                blob: "7345216a0785dc7086e8c245b2a9d3896ce2b756"),
            .git("vocab.json", size: 2_776_833, blob: "4783fe10ac3adce15ac8f358ef5462739852c569"),
        ])

    /// The cleanup models, smallest first.
    static let models = [qwen3_0_6B, qwen3_1_7B, qwen3_4B]
}
