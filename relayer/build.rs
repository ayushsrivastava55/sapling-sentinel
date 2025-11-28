fn main() {
    tonic_build::configure()
        .build_server(false)
        .compile_protos(&["proto/compact_formats.proto"], &["proto"])
        .expect("failed to compile proto");
}
