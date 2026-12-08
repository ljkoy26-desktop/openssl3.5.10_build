# OpenSSL 3.5.10 빌드 방법 (Orange8 배포용, #41222)

- 소스: https://github.com/openssl/openssl/releases/download/openssl-3.5.10/openssl-3.5.10.tar.gz
  - SHA256 `809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03` (`openssl-3.5.10.tar.gz.sha256`와 일치 확인)
- `openssl-3.5.10` 폴더는 위 압축 파일을 그대로 푼 원본 소스입니다 (빌드 결과물 없음).

## 대용량 파일 (repo 미포함)

용량 문제로 아래 파일은 git 에 올리지 않았습니다 (`.gitignore` 처리). 직접 받아서 이 폴더에 두세요.

| 파일명 | 크기 | 다운로드 |
|---|---|---|
| `openssl-3.5.10.tar.gz` | 약 51MB | https://github.com/openssl/openssl/releases/download/openssl-3.5.10/openssl-3.5.10.tar.gz |
| `빌드에 필요한 파일.zip` | 약 586MB | 구글 드라이브 (아래 경로). 안에 `strawberry-perl-5.42.3.1\`, `nasm-3.02\`, `downloads\` 원본 zip 포함 |

- `빌드에 필요한 파일.zip` 은 `build_openssl_win64.bat` 에서 `tools.zip` 이름으로 찾으므로, 받은 뒤 `tools.zip` 으로 이름을 바꿔 두세요.
- 각 도구의 원래 다운로드 URL 은 아래 [필요한 도구](#필요한-도구) 표 참고.

### 구글 드라이브 백업

위 파일 3개(`openssl-3.5.10.tar.gz`, `openssl-3.5.10.tar.gz.sha256`, `빌드에 필요한 파일.zip`)를 구글 드라이브에도 올려 두었습니다.

- 경로: `G:\내 드라이브\집과 공유\집-회사_동기화문서\개인적인거\공부관련\리눅스, DB관련 설치파일\OpenSSL_Build`

![구글 드라이브 OpenSSL_Build 폴더](docs/images/gdrive_openssl_build.png)

## 필요한 도구

| 도구 | 버전 | 받은 곳 |
|---|---|---|
| Visual Studio 2019 (v142) | Professional | 설치되어 있음 (`vcvars64.bat`) |
| Strawberry Perl (portable) | 5.42.3.1 64bit | https://github.com/StrawberryPerl/Perl-Dist-Strawberry/releases (SHA256 `6a081a81...0690`, GitHub 등록값과 일치) |
| NASM | 3.02 win64 zip | https://www.nasm.us/pub/nasm/releasebuilds/3.02/win64/ (공식 체크섬 파일 없음) |

Git for Windows 에 들어 있는 perl(MSYS)은 VC 빌드에 쓸 수 없어서 Strawberry Perl 을 씁니다.

## 빌드

```bat
call "C:\Program Files (x86)\Microsoft Visual Studio\2019\Professional\VC\Auxiliary\Build\vcvars64.bat"
set "PATH=<Strawberry Perl>\perl\bin;<NASM 폴더>;%PATH%"
cd openssl-3.5.10
perl Configure VC-WIN64A
nmake
nmake test
```

- 결과물: `libcrypto-3-x64.dll`, `libssl-3-x64.dll` (소스 폴더 바로 아래)
- 기존 3.5.2 DLL과 같은 구성: `platform: VC-WIN64A`, `/MD /O2`, `OPENSSLDIR: C:\Program Files\Common Files\SSL`
- `nmake` 는 순차 빌드라 컴파일 약 1시간, 테스트 추가 소요 (2026-12-07 기준)
