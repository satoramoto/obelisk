// rustls picks its crypto provider from its crate features and panics at the first handshake when it
// cannot (docs/engine.md, "Packaging for fleet nodes"). Building a client config needs that same
// provider, so this fails the build where a live connection would have panicked.
#[test]
fn rustls_has_a_crypto_provider() {
    let config =
        rustls::ClientConfig::builder().with_root_certificates(rustls::RootCertStore::empty()).with_no_client_auth();

    assert!(config.alpn_protocols.is_empty());
}
