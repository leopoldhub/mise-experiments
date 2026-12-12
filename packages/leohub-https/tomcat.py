import json
import os
from pathlib import Path
import subprocess
from tempfile import NamedTemporaryFile
from xml.dom import Node, minidom

BLOCK = Path(__file__).with_name('connectors.xml')
BEGIN = 'leohub:tomcat:https:begin'
END = 'leohub:tomcat:https:end'


def server_configs():
    installs = json.loads(subprocess.check_output(['mise', 'ls', '--installed', '--json', 'tomcat']))
    homes = set()
    for install in installs:
        home = Path(install['install_path'])
        homes.add(home)
        homes.update(p for p in home.iterdir() if p.is_dir())
    tools = Path(r'C:\tools')
    if tools.is_dir():
        homes.update(p for p in tools.iterdir() if (p / 'bin/catalina.bat').is_file())
    return sorted({p.resolve() for home in homes if (p := home / 'conf/server.xml').is_file()})


def is_http(node):
    if node.nodeName != 'Connector':
        return False
    protocol = node.getAttribute('protocol').lower()
    return (protocol in ('', 'http/1.1') or protocol.startswith('org.apache.coyote.http11.')
            or node.getAttribute('scheme').lower() == 'https' or node.getAttribute('SSLEnabled').lower() == 'true')


def update_connectors(path):
    doc = minidom.parse(str(path))
    services = [n for n in doc.documentElement.childNodes if n.nodeName == 'Service']
    children = [n for service in services for n in service.childNodes]
    http = [n for n in children if is_http(n)]
    comments = [n for n in children if n.nodeType == Node.COMMENT_NODE]
    begin = [n for n in comments if n.data.strip() == BEGIN]
    end = [n for n in comments if n.data.strip() == END]
    if len(begin) != len(end) or len(begin) > 1:
        raise ValueError(f'Invalid LeoHub markers in {path}')
    if begin or http:
        anchor = (begin or http)[0]
        service = anchor.parentNode
    elif len(services) == 1:
        service = services[0]
        anchor = next((n for n in service.childNodes if n.nodeName == 'Engine'), None)
    else:
        raise ValueError(f'Cannot choose a Service for ports 8080/8443 in {path}')
    if any(n.parentNode is not service for n in http):
        raise ValueError(f'HTTP connectors span multiple Services in {path}')

    remove = list(http)
    if begin:
        node = anchor
        while node is not end[0]:
            if node is None:
                raise ValueError(f'Unmatched end marker in {path}')
            if node is anchor or (node.nodeType == Node.TEXT_NODE and not node.data.strip()):
                remove.append(node)
            node = node.nextSibling
        remove.append(end[0])

    before = doc.toxml()
    block = minidom.parseString('<block>' + BLOCK.read_text(encoding='utf-8').strip() + '</block>')
    for n in block.documentElement.childNodes:
        service.insertBefore(doc.importNode(n, True), anchor)
    for n in remove:
        service.removeChild(n)
    if doc.toxml() == before:
        return
    with NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        temp_path = Path(tmp.name)
    try:
        temp_path.write_bytes(doc.toxml(encoding=doc.encoding or 'UTF-8'))
        if os.name == 'nt':
            from windows import powershell
            # File.Replace retains the destination ACL as well as replacing atomically.
            powershell('[IO.File]::Replace($env:LEOHUB_TEMP, $env:LEOHUB_SERVER_XML, [NullString]::Value)',
                       LEOHUB_TEMP=str(temp_path), LEOHUB_SERVER_XML=str(path))
        else:
            temp_path.replace(path)
        print(f'Updated {path}')
    finally:
        temp_path.unlink(missing_ok=True)
