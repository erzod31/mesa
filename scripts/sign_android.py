"""Generate a private family signing key once. Do not commit or lose this key."""
from pathlib import Path
import getpass
import secrets
import subprocess

root = Path(__file__).resolve().parents[1]
directory = root / '.tools' / 'signing'


def restrict_signing_acl(path: Path) -> None:
    """Limit the family signing keys to the current user and SYSTEM.

    The keystore, its password and the Ed25519 private key authorize binary
    updates and APK installs, so they must never be readable by other local
    accounts. Best-effort: a failure keeps the default ACL.
    """
    try:
        user = getpass.getuser()
        # Directory: grant with inheritance so files created later stay private.
        subprocess.run(
            ['icacls', str(path), '/inheritance:r', '/grant:r',
             f'{user}:(OI)(CI)F', 'SYSTEM:(OI)(CI)F'],
            check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        # Existing files: explicit Full control. The (OI)(CI) inheritance flags
        # are invalid on files and would leave an empty DACL if applied with /t.
        for entry in path.iterdir():
            if entry.is_file():
                subprocess.run(
                    ['icacls', str(entry), '/inheritance:r', '/grant:r',
                     f'{user}:F', 'SYSTEM:F'],
                    check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                )
    except Exception:
        pass


directory.mkdir(parents=True, exist_ok=True)
password_file = directory / 'password'
key = directory / 'mesa-family.jks'
if not password_file.exists():
    password_file.write_text(secrets.token_urlsafe(36), encoding='utf-8')
password = password_file.read_text(encoding='utf-8')
if not key.exists():
    subprocess.run([r'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe', '-genkeypair', '-keystore', str(key), '-storepass:file', str(password_file), '-keypass:file', str(password_file), '-alias', 'mesa', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000', '-dname', 'CN=Mesa Familiar, O=Mesa'], check=True)
(root / 'client' / 'android' / 'key.properties').write_text(f'storeFile={key.as_posix()}\nstorePassword={password}\nkeyPassword={password}\nkeyAlias=mesa\n', encoding='utf-8')
restrict_signing_acl(directory)
print('Firma familiar preparada. Conserva una copia privada de .tools/signing.')
