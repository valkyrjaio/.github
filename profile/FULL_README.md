<p align="center"><a href="https://valkyrja.io" target="_blank">
    <img src="https://raw.githubusercontent.com/valkyrjaio/art/refs/heads/26.x/long-banner/orange/default.png" width="100%">
</a></p>

# Valkyrja

[Valkyrja][valkyrja url] is a framework for multi-protocol applications: HTTP,
CLI, gRPC, and queues.

Valkyrja (pronounced "Valk-ear-ya") is the Old Norse spelling for Valkyrie, a
mythical creature that would guide warriors to Valhalla after death. In a
similar sense, the Valkyrja framework guides your application to be in a
better state — fast, light, and robust, doing the heavy lifting so you can
focus on what you're building.

Get Started
-----------

| Language       | Implemented             | Framework                              | Build tool                         | Starter app                              |
| -------------- | ----------------------- | -------------------------------------- | ---------------------------------- | ---------------------------------------- |
| **PHP**        | HTTP, CLI, gRPC, queues | [Valkyrja PHP][valkyrja-php url]       | [Sindri PHP][sindri-php url]       | [Starter App PHP][starter-php url]       |
| **Java**       | HTTP, CLI, gRPC         | [Valkyrja Java][valkyrja-java url]     | [Sindri Java][sindri-java url]     | [Starter App Java][starter-java url]     |
| **Go**         | HTTP, CLI               | [Valkyrja Go][valkyrja-go url]         | [Sindri Go][sindri-go url]         | [Starter App Go][starter-go url]         |
| **TypeScript** | HTTP, CLI               | [Valkyrja TypeScript][valkyrja-ts url] | [Sindri TypeScript][sindri-ts url] | [Starter App TypeScript][starter-ts url] |
| **Python**     | Just started            | [Valkyrja Python][valkyrja-python url] | [Sindri Python][sindri-python url] | [Starter App Python][starter-python url] |

To start a new application, open a starter app and select "Use this template".
For PHP, `composer create-project valkyrja/application your-project` does the
same.

The Ecosystem
-------------

Surrounding the framework are tools, integrations, and shared conventions:

- **Build tool** — Sindri scaffolds applications and generates cache files
  for faster runtime performance: [sindri-php][sindri-php url],
  [sindri-java][sindri-java url], [sindri-go][sindri-go url],
  [sindri-python][sindri-python url], [sindri-ts][sindri-ts url]
- **Worker runtimes** — persistent-worker integrations for production:
  [OpenSwoole][openswoole url], [FrankenPHP][frankenphp url],
  [RoadRunner][roadrunner url] _(PHP)_; [Netty][netty url],
  [Jetty][jetty url], [Tomcat][tomcat url] _(Java)_
- **Docker** — [valkyrja-docker-php][docker url] — ready-made containers for
  running Valkyrja applications
- **Architecture** — [architecture][architecture url] — design decisions and
  port planning across all languages
- **Shared tooling** — CI configurations, templates, and conventions live in
  dedicated repos in this organization

Explore the full list in the [repositories tab][org repos url].

Community
---------

- [valkyrja.io][valkyrja url] — project website
- [docs.valkyrja.io][docs site url] — framework documentation
- [Contributing guidelines][contributing url] — how to contribute code,
  tests, and documentation
- [Project vocabulary][vocabulary url] — canonical definitions of Valkyrja
  terms
- [Repository naming conventions][repository naming url] — how repos in this
  organization are named
- [Security policy][security url] — vulnerability disclosure procedure

[valkyrja url]: https://valkyrja.io
[docs site url]: https://docs.valkyrja.io
[valkyrja-php url]: https://github.com/valkyrjaio/valkyrja-php
[valkyrja-java url]: https://github.com/valkyrjaio/valkyrja-java
[valkyrja-go url]: https://github.com/valkyrjaio/valkyrja-go
[valkyrja-python url]: https://github.com/valkyrjaio/valkyrja-python
[valkyrja-ts url]: https://github.com/valkyrjaio/valkyrja-ts
[starter-php url]: https://github.com/valkyrjaio/valkyrja-starter-app-php
[starter-java url]: https://github.com/valkyrjaio/valkyrja-starter-app-java
[starter-go url]: https://github.com/valkyrjaio/valkyrja-starter-app-go
[starter-python url]: https://github.com/valkyrjaio/valkyrja-starter-app-python
[starter-ts url]: https://github.com/valkyrjaio/valkyrja-starter-app-ts
[sindri-php url]: https://github.com/valkyrjaio/sindri-php
[sindri-java url]: https://github.com/valkyrjaio/sindri-java
[sindri-go url]: https://github.com/valkyrjaio/sindri-go
[sindri-python url]: https://github.com/valkyrjaio/sindri-python
[sindri-ts url]: https://github.com/valkyrjaio/sindri-ts
[openswoole url]: https://github.com/valkyrjaio/valkyrja-openswoole-php
[frankenphp url]: https://github.com/valkyrjaio/valkyrja-frankenphp-php
[roadrunner url]: https://github.com/valkyrjaio/valkyrja-roadrunner-php
[netty url]: https://github.com/valkyrjaio/valkyrja-netty-java
[jetty url]: https://github.com/valkyrjaio/valkyrja-jetty-java
[tomcat url]: https://github.com/valkyrjaio/valkyrja-tomcat-java
[docker url]: https://github.com/valkyrjaio/valkyrja-docker-php
[architecture url]: https://github.com/valkyrjaio/architecture
[org repos url]: https://github.com/valkyrjaio
[contributing url]: https://github.com/valkyrjaio/.github/blob/26.x/CONTRIBUTING.md
[vocabulary url]: https://github.com/valkyrjaio/.github/blob/26.x/VOCABULARY.md
[repository naming url]: https://github.com/valkyrjaio/.github/blob/26.x/REPOSITORY_NAMING.md
[security url]: https://github.com/valkyrjaio/.github/blob/26.x/SECURITY.md
