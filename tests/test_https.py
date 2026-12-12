from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from xml.dom import minidom

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'packages/leohub-https'))
from apply import merge_java_options, TRUST_OPTIONS
from tomcat import update_connectors


class HttpsTests(unittest.TestCase):
    def test_java_options_preserve_other_properties(self):
        unrelated = '-Xmx1g -Dapp="a b"'
        flags = merge_java_options(unrelated + ' -Djavax.net.ssl.trustStore="old path" -Djavax.net.ssl.trustStorePassword=old')
        self.assertEqual(flags, unrelated + ' ' + TRUST_OPTIONS)
        self.assertEqual(merge_java_options(flags), flags)
        self.assertEqual(merge_java_options(''), TRUST_OPTIONS)

    def test_connectors_are_idempotent(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / 'server.xml'
            path.write_text('<Server><Service><!-- sample --><Connector port="8009" protocol="AJP/1.3"/>'
                            '<Connector port="80"/><Connector port="443" SSLEnabled="true"><SSLHostConfig/>'
                            '</Connector><Engine name="Catalina"/></Service></Server>')
            update_connectors(path)
            before = path.read_bytes()
            doc = minidom.parseString(before)
            self.assertEqual([n.getAttribute('port') for n in doc.getElementsByTagName('Connector')], ['8009', '8080', '8443'])
            cert, = doc.getElementsByTagName('Certificate')
            self.assertEqual(cert.getAttribute('certificateKeystorePasswordFile'), r'C:\SSL\anteniacert.pass')
            self.assertIn(b'<!-- sample -->', before)
            self.assertIn(b'<Engine name="Catalina"', before)
            update_connectors(path)
            self.assertEqual(before, path.read_bytes())

    def test_conflicting_services_leave_file_untouched(self):
        with TemporaryDirectory() as temp:
            path = Path(temp) / 'server.xml'
            original = b'<Server><Service><Connector/></Service><Service><Connector/></Service></Server>'
            path.write_bytes(original)
            with self.assertRaises(ValueError):
                update_connectors(path)
            self.assertEqual(original, path.read_bytes())


if __name__ == '__main__':
    unittest.main()
