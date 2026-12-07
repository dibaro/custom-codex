plugins { java }

repositories { mavenCentral() }

sourceSets {
    main { java.srcDir("../shared/server-origin/src/main/java") }
    test { java.srcDir("../shared/server-origin/src/test/java") }
}

tasks.withType<JavaCompile>().configureEach { options.release.set(17) }

dependencies { testImplementation("junit:junit:4.13.2") }
