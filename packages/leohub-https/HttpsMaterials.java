import java.io.*;
import java.nio.file.*;
import java.security.*;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.security.cert.X509Certificate;
import java.security.spec.PKCS8EncodedKeySpec;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;

// Run with the selected JDK's source-file launcher; no compiler or jars to distribute.
class HttpsMaterials {
    static final String APP = "anteniacert";
    static final char[] TRUST_PASSWORD = "changeit".toCharArray();
    static final SecureRandom RANDOM = new SecureRandom();

    static X509Certificate certificate(Path path) throws Exception {
        try (var in = Files.newInputStream(path)) {
            return (X509Certificate) CertificateFactory.getInstance("X.509").generateCertificate(in);
        }
    }

    static PrivateKey privateKey(Path path) throws Exception {
        String pem = Files.readString(path).replace("-----BEGIN PRIVATE KEY-----", "")
                .replace("-----END PRIVATE KEY-----", "");
        return KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(Base64.getMimeDecoder().decode(pem)));
    }

    static boolean matches(PrivateKey key, X509Certificate cert) throws Exception {
        var signature = Signature.getInstance("SHA256withRSA");
        byte[] challenge = new byte[32];
        RANDOM.nextBytes(challenge);
        signature.initSign(key);
        signature.update(challenge);
        byte[] signed = signature.sign();
        signature.initVerify(cert.getPublicKey());
        signature.update(challenge);
        return signature.verify(signed);
    }

    static void issue(Path dir) throws Exception {
        var mkcert = new ProcessBuilder("mkcert", "-cert-file", "anteniacert-cert.pem", "-key-file", "anteniacert-key.pem",
                "localhost", "127.0.0.1", "::1").directory(dir.toFile()).inheritIO();
        mkcert.environment().put("CAROOT", dir.toString());
        mkcert.environment().put("TRUST_STORES", "none"); // trust is installed separately, for CurrentUser only
        if (mkcert.start().waitFor() != 0) throw new IOException("mkcert could not issue the development certificate");
    }

    static boolean reusableLeaf(Path dir, X509Certificate ca) throws Exception {
        Path cert = dir.resolve("anteniacert-cert.pem"), key = dir.resolve("anteniacert-key.pem");
        if (!Files.exists(cert) || !Files.exists(key)) return false;
        try {
            var leaf = certificate(cert);
            leaf.verify(ca.getPublicKey());
            leaf.checkValidity();
            leaf.checkValidity(Date.from(Instant.now().plus(30, ChronoUnit.DAYS)));
            return matches(privateKey(key), leaf);
        } catch (GeneralSecurityException invalid) {
            return false;
        }
    }

    static KeyStore readStore(Path path, String type, char[] password) throws Exception {
        var store = KeyStore.getInstance(type);
        if (Files.exists(path)) {
            try (var in = Files.newInputStream(path)) {
                store.load(in, password);
                return store;
            } catch (IOException | GeneralSecurityException invalid) {
                // Derived data: rebuild from the PEMs or the vendor trust anchors.
            }
        }
        store.load(null, password);
        return store;
    }

    static void save(Path path, KeyStore store, char[] password) throws Exception {
        Path tmp = Files.createTempFile(path.getParent(), ".keystore-", ".tmp");
        try {
            try (var out = Files.newOutputStream(tmp)) { store.store(out, password); }
            Files.move(tmp, path, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } finally { Files.deleteIfExists(tmp); }
    }

    static void appStore(Path path, String type, char[] password, PrivateKey key, Certificate[] chain) throws Exception {
        var store = readStore(path, type, password);
        if (Arrays.equals(chain, store.getCertificateChain(APP)) && key.equals(store.getKey(APP, password))) return;
        store.load(null, password);
        store.setKeyEntry(APP, key, password, chain);
        save(path, store, password);
    }

    static void trustStore(Path target, X509Certificate ca) throws Exception {
        var cacerts = Path.of(System.getProperty("java.home"), "lib", "security", "cacerts");
        var vendor = KeyStore.getInstance(cacerts.toFile(), TRUST_PASSWORD);
        var desired = new HashMap<String, Certificate>();
        for (String alias : Collections.list(vendor.aliases())) {
            if (vendor.isCertificateEntry(alias)) desired.put(alias, vendor.getCertificate(alias));
        }
        if (desired.isEmpty()) throw new KeyStoreException("No trust anchors in " + cacerts);
        desired.put("leohub-development-ca", ca);
        var store = readStore(target, "JKS", TRUST_PASSWORD);
        var current = new HashMap<String, Certificate>();
        for (String alias : Collections.list(store.aliases())) current.put(alias, store.getCertificate(alias));
        if (current.equals(desired)) return;
        store.load(null, TRUST_PASSWORD);
        for (var entry : desired.entrySet()) store.setCertificateEntry(entry.getKey(), entry.getValue());
        save(target, store, TRUST_PASSWORD);
    }

    public static void main(String[] args) throws Exception {
        Path dir = Path.of(args[0]).toAbsolutePath();
        Path root = dir.resolve("rootCA.pem"), rootKey = dir.resolve("rootCA-key.pem");
        if (!Files.exists(root) && !Files.exists(rootKey) && !Files.exists(dir.resolve(".generated"))) issue(dir);
        var ca = certificate(root);
        ca.checkValidity();
        if (ca.getBasicConstraints() < 0 || !matches(privateKey(rootKey), ca)) {
            throw new KeyStoreException("Invalid development CA/key pair in " + dir);
        }
        if (!reusableLeaf(dir, ca)) issue(dir);
        var leaf = certificate(dir.resolve("anteniacert-cert.pem"));
        var key = privateKey(dir.resolve("anteniacert-key.pem"));
        leaf.verify(ca.getPublicKey());
        if (!matches(key, leaf)) throw new KeyStoreException("Application certificate and key do not match");
        Path pass = dir.resolve("anteniacert.pass");
        if (!Files.exists(pass)) {
            byte[] secret = new byte[32];
            RANDOM.nextBytes(secret);
            Files.writeString(pass, Base64.getEncoder().encodeToString(secret), StandardOpenOption.CREATE_NEW);
        }
        char[] password = Files.readString(pass).strip().toCharArray();
        if (password.length < 6) throw new KeyStoreException("Invalid application keystore password file");
        Certificate[] chain = {leaf, ca};
        appStore(dir.resolve("anteniacert.p12"), "PKCS12", password, key, chain);
        appStore(dir.resolve("anteniacert.jks"), "JKS", password, key, chain);
        trustStore(dir.resolve("java-trust.jks"), ca);
    }
}
