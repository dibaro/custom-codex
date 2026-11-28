# Third-party notices

The repository's MIT license covers original Custom Codex code and
documentation. It does not replace the licenses of third-party components.

## Gradle wrapper

`gradlew`, `gradlew.bat`, and `gradle/wrapper/gradle-wrapper.jar` are Gradle
wrapper components, licensed under Apache License 2.0. The scripts retain
their original copyright and SPDX notices. A copy of that license is included
in [LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt).

Gradle: <https://github.com/gradle/gradle>

## Downloaded dependencies

Dependencies are obtained by npm and Gradle and retain their respective
licenses. In particular:

| Component | License | Source |
| --- | --- | --- |
| ws | MIT | <https://github.com/websockets/ws> |
| AndroidX and Jetpack Compose | Apache-2.0 | <https://android.googlesource.com/platform/frameworks/support/> |
| Kotlin, kotlinx.coroutines, kotlinx.serialization | Apache-2.0 | <https://github.com/JetBrains/kotlin> |
| OkHttp and MockWebServer | Apache-2.0 | <https://github.com/square/okhttp> |
| JUnit 4 | EPL-1.0 | <https://github.com/junit-team/junit4> |

This is an overview of direct dependency families, not a replacement for their
license files or a complete inventory of transitive dependencies. Consult the
resolved packages and their notices when redistributing a build.

## Separately installed runtimes and tools

Codex, model services, Android SDK tools, the JDK, and Docker images are not
licensed by this repository. Install and use them under their own applicable
licenses and terms. No OpenAI credentials, runtime binaries, or service access
are included in Custom Codex's MIT grant.
