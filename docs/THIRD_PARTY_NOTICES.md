# Third-party notices

Outloud Lite is a derivative of [OutLoud by Max Nowack](https://github.com/maxnowack/OutLoud). Preserve the complete upstream MIT copyright and licence in `LICENSE` in source and packaged distributions. That licence permits commercial use subject to its notice requirements. The fork should have distinct product identity and make its changes clear.

The cleanup prompt derives from [Ghost Pepper](https://github.com/matthartman/ghost-pepper), MIT licensed, as credited in `CleanupPrompt.swift` and the app's acknowledgements.

[FluidAudio](https://github.com/FluidInference/FluidAudio) is used under Apache License 2.0. Preserve its applicable notices and those of packaged transitive components. System frameworks, including SQLite and Foundation Models, come from macOS.

[Parakeet TDT 0.6B v3 by NVIDIA](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) is identified in the pinned model catalogue as CC BY 4.0. The CoreML conversion is supplied by [FluidInference](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml). Preserve attribution, identify conversion/fork changes where required, and verify the model card and applicable licence at the pinned revision before commercial publication. Model weights are downloaded separately and are excluded from this repository's release archive.

The final release gate includes a dependency and model-notice audit against the locked versions. These notices describe the current intended package and do not replace that artifact-specific check.

[Argmax Open-Source SDK / WhisperKit](https://github.com/argmaxinc/argmax-oss-swift), pinned to 1.1.1, is MIT licensed. Its vendored Hugging Face components carry Apache 2.0 notices in its NOTICES file. The release script includes the complete Argmax LICENSE and NOTICES. [OpenAI Whisper](https://github.com/openai/whisper) and the [Argmax CoreML conversions](https://huggingface.co/argmaxinc/whisperkit-coreml) are MIT licensed; the catalogue identifies conversion provenance. Original OpenAI tokenizers and conversion assets are separately downloaded at pinned revisions and verified against the catalogue's hashes.
