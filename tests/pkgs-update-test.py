#!/usr/bin/env python3
"""Exercise the omarchy-pkgs checkout fast-forward without touching Omarchy."""
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]


def run(*args, cwd=None, check=True):
    result = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if check:
        assert result.returncode == 0, result.stdout + result.stderr
    return result


def git(*args, cwd=None):
    return run('git', *args, cwd=cwd).stdout.strip()


def update(repo, enabled='1'):
    script = (
        'set -euo pipefail\n'
        f'source "{root}/lib/pkgs-update.sh"\n'
        f'update_pkgs_checkout "{repo}" origin "{enabled}"\n'
    )
    return run('bash', '-c', script, check=False)


def publish(publisher, message, contents):
    for name, text in contents.items():
        path = publisher / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    run('git', 'add', '-A', cwd=publisher)
    run('git', 'commit', '-qm', message, cwd=publisher)
    run('git', 'push', '-q', 'origin', 'master', cwd=publisher)
    return git('rev-parse', 'HEAD', cwd=publisher)


with tempfile.TemporaryDirectory() as directory:
    temp = Path(directory)
    publisher = temp / 'publisher'
    remote = temp / 'remote.git'
    clone = temp / 'clone'
    run('git', 'init', '-q', '--bare', str(remote))
    run('git', 'init', '-q', '-b', 'master', str(publisher))
    run('git', 'config', 'user.name', 'Test', cwd=publisher)
    run('git', 'config', 'user.email', 'test@example.invalid', cwd=publisher)
    (publisher / 'PKGBUILD').write_text('pkgrel=1\n')
    run('git', 'add', '.', cwd=publisher)
    run('git', 'commit', '-qm', 'base recipes', cwd=publisher)
    run('git', 'remote', 'add', 'origin', str(remote), cwd=publisher)
    run('git', 'push', '-qu', 'origin', 'master', cwd=publisher)
    run('git', 'clone', '-q', '-b', 'master', str(remote), str(clone))
    run('git', 'symbolic-ref', 'refs/remotes/origin/HEAD', 'refs/remotes/origin/master', cwd=clone)

    base = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert result.returncode == 0
    assert 'Updated' not in result.stdout + result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == base
    print('ok - current checkout is left alone')

    (clone / 'PKGBUILD').write_text('pkgrel=0\n')
    result = update(clone)
    assert not result.stdout and not result.stderr
    run('git', 'checkout', '--', 'PKGBUILD', cwd=clone)
    print('ok - up-to-date local changes stay quiet')

    target = publish(publisher, 'pkgrel 2', {'PKGBUILD': 'pkgrel=2\n'})
    result = update(clone)
    assert 'Updated omarchy-pkgs master' in result.stdout
    assert git('rev-parse', 'HEAD', cwd=clone) == target
    assert (clone / 'PKGBUILD').read_text() == 'pkgrel=2\n'
    print('ok - clean default branch fast-forwards')

    (clone / 'untracked').write_text('local scratch\n')
    target = publish(publisher, 'pkgrel 3', {'PKGBUILD': 'pkgrel=3\n'})
    result = update(clone)
    assert 'Updated omarchy-pkgs master' in result.stdout
    assert git('rev-parse', 'HEAD', cwd=clone) == target
    assert (clone / 'untracked').read_text() == 'local scratch\n'
    print('ok - unrelated untracked files do not block the update')

    (clone / 'PKGBUILD').write_text('pkgrel=9\n')
    publish(publisher, 'pkgrel 4', {'PKGBUILD': 'pkgrel=4\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert 'local changes' in result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    run('git', 'checkout', '--', 'PKGBUILD', cwd=clone)
    update(clone)
    print('ok - tracked local changes are preserved')

    run('git', 'switch', '-q', 'master', cwd=clone)
    (clone / 'local.txt').write_text('local commit\n')
    run('git', 'add', 'local.txt', cwd=clone)
    run('git', 'commit', '-qm', 'local commit', cwd=clone)
    publish(publisher, 'pkgrel 5', {'PKGBUILD': 'pkgrel=5\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert 'diverged' in result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    run('git', 'reset', '--hard', 'origin/master', cwd=clone)
    print('ok - diverged history is preserved')

    run('git', 'switch', '-q', '--detach', cwd=clone)
    publish(publisher, 'pkgrel 6', {'PKGBUILD': 'pkgrel=6\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert 'detached' in result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    run('git', 'switch', '-q', 'master', cwd=clone)
    run('git', 'reset', '--hard', 'origin/master', cwd=clone)
    print('ok - detached checkout is left alone')

    run('git', 'switch', '-qc', 'feature', cwd=clone)
    target = publish(publisher, 'pkgrel 7', {'PKGBUILD': 'pkgrel=7\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert 'Updated' not in result.stdout + result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    assert git('rev-parse', 'master', cwd=clone) == target
    run('git', 'switch', '-q', 'master', cwd=clone)
    run('git', 'reset', '--hard', 'origin/master', cwd=clone)
    print('ok - a non-default branch is left alone while the base ref advances')

    (clone / 'newfile').write_text('local version\n')
    publish(publisher, 'add newfile', {'newfile': 'remote version\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone)
    assert 'could not fast-forward' in result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    (clone / 'newfile').unlink()
    result = update(clone)
    assert 'Updated omarchy-pkgs master' in result.stdout
    print('ok - colliding untracked files fail safely')

    publish(publisher, 'pkgrel 8', {'PKGBUILD': 'pkgrel=8\n'})
    before = git('rev-parse', 'HEAD', cwd=clone)
    result = update(clone, '0')
    assert 'Updated' not in result.stdout + result.stderr
    assert git('rev-parse', 'HEAD', cwd=clone) == before
    print('ok - update can be disabled')

    result = update(temp / 'absent')
    assert result.returncode == 0 and not result.stdout and not result.stderr
    run('git', 'remote', 'set-url', 'origin', str(temp / 'missing'), cwd=clone)
    result = update(clone)
    assert 'could not fetch' in result.stderr
    print('ok - missing checkout and remote warn without failing')
