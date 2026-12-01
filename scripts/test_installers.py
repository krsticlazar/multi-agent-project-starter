import io
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest
import zipfile


REPO = Path(__file__).resolve().parents[1]


def run(*args, cwd=None):
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True, check=True).stdout


def installers():
    if os.name == 'nt':
        git_root = Path(run('git', '--exec-path').strip()).parents[2]
        bash = git_root / 'bin' / 'bash.exe'
        if bash.is_file():
            yield [str(bash)], 'install.sh'
    elif shutil.which('bash'):
        yield ['bash'], 'install.sh'
    for powershell in ('powershell', 'pwsh'):
        if shutil.which(powershell):
            yield [powershell, '-NoProfile', '-NonInteractive', '-File'], 'install.ps1'


def link_directory(target, link):
    if os.name == 'nt':
        import _winapi

        _winapi.CreateJunction(str(target), str(link))
    else:
        link.symlink_to(target, target_is_directory=True)


class InstallerTests(unittest.TestCase):
    def test_source_archive_and_safe_installation(self):
        shells = list(installers())
        self.assertTrue(shells, 'At least one supported installer shell is required.')
        with tempfile.TemporaryDirectory(prefix='starter install test ') as temporary:
            scratch = Path(temporary)
            source = scratch / 'source bundle'
            shutil.copytree(REPO / 'scripts', source / 'scripts')
            shutil.copyfile(REPO / '.gitignore', source / '.gitignore')
            template = source / 'template'
            files = {
                '.gitignore': '/.runtime/\n',
                'ASK_ME.md': 'Bootstrap instructions\n',
                'AGENTS.md': 'Shared instructions\n',
                '.claude/agents/director.md': 'Claude agent\n',
                '.codex/agents/director.toml': 'Codex agent\n',
                '.agents/skills/checkpoint/SKILL.md': 'Shared skill\n',
                '.runtime/STATE.md': 'local fixture\n',
                '.claude/settings.local.json': 'local fixture\n',
                '.env.local': 'local fixture\n',
            }
            for relative, contents in files.items():
                file = template / relative
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(contents, encoding='utf-8')

            run('git', 'init', '--quiet', str(source))
            run('git', '-C', str(source), 'add', '.')
            tree = run('git', '-C', str(source), 'write-tree').strip()
            archive = scratch / 'source snapshot.zip'
            run('git', '-C', str(source), 'archive', '--format=zip', '--prefix=bundle/', '-o', str(archive), tree)
            with zipfile.ZipFile(archive) as package:
                entries = package.namelist()
                self.assertIn('bundle/template/.agents/skills/checkpoint/SKILL.md', entries)
                self.assertTrue(all('/.git/' not in entry and '/.runtime/' not in entry for entry in entries))
                self.assertNotIn('bundle/template/.env.local', entries)
                self.assertNotIn('bundle/template/.claude/settings.local.json', entries)
                package.extractall(scratch)

            for index, (shell, script_name) in enumerate(shells):
                with self.subTest(shell=shell[0]):
                    script = scratch / 'bundle' / 'scripts' / script_name
                    fresh = scratch / f'fresh project {index}'
                    run(*shell, str(script), str(fresh))
                    self.assertFalse((fresh / '.git').exists())
                    self.assertEqual((fresh / '.gitignore').read_text(), files['.gitignore'])
                    self.assertTrue((fresh / '.codex/agents/director.toml').is_file())
                    self.assertTrue((fresh / '.claude/agents/director.md').is_file())
                    self.assertTrue((fresh / '.agents/skills/checkpoint/SKILL.md').is_file())

                    existing = scratch / f'existing project {index}'
                    link_target = scratch / f'other directory {index}'
                    link_target.mkdir()
                    run('git', 'init', '--quiet', str(existing))
                    run('git', '-C', str(existing), 'remote', 'add', 'origin', 'https://example.invalid/project.git')
                    original_config = (existing / '.git/config').read_bytes()
                    (existing / 'AGENTS.md').write_bytes(b'User instructions\r\n')
                    (existing / '.gitignore').write_bytes(b'private-project-file\r\n')
                    (existing / '.codex').write_bytes(b'Blocked directory')
                    link_directory(link_target, existing / '.claude')

                    script = source / 'scripts' / script_name
                    output = run(*shell, str(script), str(existing))
                    self.assertIn('Kept existing AGENTS.md', output)
                    self.assertIn('Kept existing .gitignore', output)
                    self.assertEqual((existing / 'AGENTS.md').read_bytes(), b'User instructions\r\n')
                    self.assertEqual((existing / '.gitignore').read_bytes(), b'private-project-file\r\n')
                    self.assertEqual((existing / '.codex').read_bytes(), b'Blocked directory')
                    self.assertEqual((existing / '.git/config').read_bytes(), original_config)
                    self.assertEqual(list(link_target.iterdir()), [])
                    self.assertFalse((existing / '.runtime').exists())
                    self.assertFalse((existing / '.env.local').exists())
                    self.assertFalse((existing / '.claude/settings.local.json').exists())
                    self.assertTrue((existing / 'ASK_ME.md').is_file())
                    self.assertIn('Kept existing ASK_ME.md', run(*shell, str(script), str(existing)))
                    with self.assertRaises(subprocess.CalledProcessError):
                        run(*shell, str(script), str(template / 'bad destination'))
                    self.assertFalse((template / 'bad destination').exists())

    def test_reject_linked_template_overlap(self):
        with tempfile.TemporaryDirectory(prefix='starter link test ') as temporary:
            scratch = Path(temporary)
            source = scratch / 'source'
            template = source / 'template'
            template.mkdir(parents=True)
            shutil.copytree(REPO / 'scripts', source / 'scripts')
            alias = scratch / 'template alias'
            link_directory(template, alias)
            linked_source = scratch / 'linked source'
            shutil.copytree(REPO / 'scripts', linked_source / 'scripts')
            link_directory(template, linked_source / 'template')
            for shell, script_name in installers():
                with self.subTest(shell=shell[0]):
                    destination = alias / 'new child'
                    with self.assertRaises(subprocess.CalledProcessError):
                        run(*shell, str(source / 'scripts' / script_name), str(destination))
                    self.assertFalse(destination.exists())
                    with self.assertRaises(subprocess.CalledProcessError):
                        run(*shell, str(linked_source / 'scripts' / script_name), str(scratch / 'new target'))
                    self.assertFalse((scratch / 'new target').exists())

    def test_web_install_from_archive(self):
        shells = [shell for shell, script_name in installers() if script_name == 'install.ps1']
        if not shells:
            self.skipTest('PowerShell is not available.')
        # Stands in for the download so the check runs offline with the documented scriptblock call.
        command = (
            "function Invoke-WebRequest([string]$Uri, [string]$OutFile, [switch]$UseBasicParsing) {"
            " if ($Uri -ne $env:STARTER_URI) { throw \"Unexpected URI $Uri\" }"
            " Copy-Item -LiteralPath $env:STARTER_ARCHIVE -Destination $OutFile }"
            " Set-Location -LiteralPath $env:STARTER_WORK;"
            " & ([scriptblock]::Create((Get-Content -Raw -LiteralPath $env:STARTER_WEB_INSTALL)))"
            " -Ref $env:STARTER_REF"
        )
        with tempfile.TemporaryDirectory(prefix='starter web test ') as temporary:
            scratch = Path(temporary)
            archive = scratch / 'archive.zip'
            root = 'multi-agent-project-starter-main/'
            with zipfile.ZipFile(archive, 'w') as package:
                package.writestr(root + 'template/ASK_ME.md', 'Bootstrap instructions\n')
                package.writestr(root + 'template/.claude/agents/director.md', 'Claude agent\n')
            for index, shell in enumerate(shells):
                with self.subTest(shell=shell[0]):
                    temp = scratch / f'temp {index}'
                    temp.mkdir()
                    target = scratch / f'project {index}'
                    target.mkdir()
                    env = dict(
                        os.environ,
                        TEMP=str(temp),
                        TMP=str(temp),
                        STARTER_URI='https://github.com/krsticlazar/multi-agent-project-starter/archive/main.zip',
                        STARTER_ARCHIVE=str(archive),
                        STARTER_WORK=str(target),
                        STARTER_WEB_INSTALL=str(REPO / 'scripts' / 'install.ps1'),
                        STARTER_REF='main',
                    )
                    web = [shell[0], '-NoProfile', '-NonInteractive', '-Command', command]
                    output = subprocess.run(web, env=env, capture_output=True, text=True, check=True).stdout
                    self.assertIn('Installed ASK_ME.md', output)
                    self.assertEqual((target / '.claude/agents/director.md').read_text(), 'Claude agent\n')
                    (target / 'ASK_ME.md').write_text('User edit\n')
                    output = subprocess.run(web, env=env, capture_output=True, text=True, check=True).stdout
                    self.assertIn('Kept existing ASK_ME.md', output)
                    self.assertEqual((target / 'ASK_ME.md').read_text(), 'User edit\n')
                    self.assertEqual(list(temp.iterdir()), [])

                    # A pinned ref must match the archive root, so this archive is rejected.
                    (scratch / f'pinned {index}').mkdir()
                    pinned = dict(env, STARTER_REF='a' * 40, STARTER_WORK=str(scratch / f'pinned {index}'))
                    pinned['STARTER_URI'] = pinned['STARTER_URI'].replace('main.zip', 'a' * 40 + '.zip')
                    with self.assertRaises(subprocess.CalledProcessError):
                        subprocess.run(web, env=pinned, capture_output=True, text=True, check=True)
                    self.assertEqual(list((scratch / f'pinned {index}').iterdir()), [])
                    self.assertEqual(list(temp.iterdir()), [])

    def test_web_install_bash_from_archive(self):
        shells = [shell for shell, script_name in installers() if script_name == 'install.sh']
        if not shells or not shutil.which('tar'):
            self.skipTest('Bash and tar are not available.')
        with tempfile.TemporaryDirectory(prefix='starter web bash test ') as temporary:
            scratch = Path(temporary)
            archive = scratch / 'archive.tar.gz'
            root = 'multi-agent-project-starter-main/'
            with tarfile.open(archive, 'w:gz') as package:
                for name, text in (('ASK_ME.md', 'Bootstrap instructions\n'), ('.claude/agents/director.md', 'Claude agent\n')):
                    data = text.encode()
                    info = tarfile.TarInfo(root + 'template/' + name)
                    info.size = len(data)
                    package.addfile(info, io.BytesIO(data))
            # Stands in for the download so the check runs offline with the documented piped call.
            script = (
                'curl() { [ "$4" = "$STARTER_URI" ] || { echo "Unexpected URI $4" >&2; return 1; }; '
                'cp -- "$STARTER_ARCHIVE" "$3"; }\n'
                + (REPO / 'scripts' / 'install.sh').read_text(encoding='utf-8')
            )
            temp = scratch / 'temp'
            temp.mkdir()
            env = dict(
                os.environ,
                TMPDIR=temp.as_posix(),
                STARTER_URI='https://github.com/krsticlazar/multi-agent-project-starter/archive/main.tar.gz',
                STARTER_ARCHIVE=archive.as_posix(),
            )

            target = scratch / 'project'
            target.mkdir()

            def web(*args, environment=env, cwd=target):
                return subprocess.run(
                    [*shells[0], '-s', '--', *args], input=script, cwd=cwd, env=environment,
                    capture_output=True, text=True, check=True,
                ).stdout

            self.assertIn('Installed ASK_ME.md', web())
            self.assertEqual((target / '.claude/agents/director.md').read_text(), 'Claude agent\n')
            (target / 'ASK_ME.md').write_text('User edit\n')
            self.assertIn('Kept existing ASK_ME.md', web())
            self.assertEqual((target / 'ASK_ME.md').read_text(), 'User edit\n')
            self.assertEqual(list(temp.iterdir()), [])

            # A pinned ref must match the archive root, so this archive is rejected.
            pinned = dict(env, STARTER_URI=env['STARTER_URI'].replace('main.tar.gz', 'a' * 40 + '.tar.gz'))
            for args in (('pinned', 'a' * 40), ('pinned', 'Main')):
                with self.assertRaises(subprocess.CalledProcessError):
                    web(*args, environment=pinned, cwd=scratch)
            self.assertFalse((scratch / 'pinned').exists())
            self.assertEqual(list(temp.iterdir()), [])

    def test_install_public_template(self):
        with tempfile.TemporaryDirectory(prefix='starter payload test ') as temporary:
            for index, (shell, script_name) in enumerate(installers()):
                with self.subTest(shell=shell[0]):
                    target = Path(temporary) / f'project {index}'
                    # A local run must name its destination instead of installing into the current directory.
                    with self.assertRaises(subprocess.CalledProcessError):
                        run(*shell, str(REPO / 'scripts' / script_name), cwd=temporary)
                    self.assertFalse((Path(temporary) / 'ASK_ME.md').exists())
                    run(*shell, str(REPO / 'scripts' / script_name), str(target))
                    for relative in (
                        'ASK_ME.md',
                        'AGENTS.md',
                        'CLAUDE.md',
                        'docs/WORKFLOW.md',
                        'docs/COMMUNICATION.md',
                        '.codex/config.toml',
                        '.claude/settings.json',
                        '.ignore',
                        '.agents/skills/project-checkpoint/SKILL.md',
                    ):
                        self.assertEqual((target / relative).read_bytes(), (REPO / 'template' / relative).read_bytes())
                    self.assertFalse((target / '.runtime').exists())
                    self.assertFalse((target / 'tools').exists())


if __name__ == '__main__':
    unittest.main()
