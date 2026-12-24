# Polylect

Polylect is an iOS app for chatting with AI models. Connect to an
OpenAI-compatible API, choose a model, and revisit conversations saved on your
device.

## Start a chat

1. In **Settings**, tap **Add Connection**. Enter a name, your provider's API
   base URL, and an API key if the provider requires one.
2. Tap **Refresh Models**, turn on the models you want to use, and tap **Save**.
3. Return to the chat, pick one of the enabled models, and send a message.

## Build and test

Polylect targets iOS 26 and requires Swift 6.2 or later.

On Linux, run these commands from the repository root with Swift, Python 3,
and xtool available on your PATH. The launcher locates the active Swift
toolchain when you use Swiftly. The VS Code build task and BSP server use
the same launcher.

```sh
xtool dev
```

The Swift package includes a `PolylectTests` target with tests for connection
settings and chat history. See [Tests/PolylectTests](Tests/PolylectTests).

## License

All rights reserved. See [LICENSE.md](LICENSE.md).
