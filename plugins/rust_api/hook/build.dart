import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';
import 'package:setup_hooks/setup_hooks.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (input.userDefines['build_assets'] == false) {
      stdout.writeln('Skipping the Rust build: user-define build_assets=false');
      return;
    }
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: _cratePath,
      extraCargoEnvironmentVariables: {
        ..._bindgenEnvironment(input),
        ..._trimmedPathEnvironment(input),
      },
    ).run(input: input, output: output);
  });
}

const _cratePath = 'rust';

Map<String, String> _trimmedPathEnvironment(BuildInput input) {
  if (!input.config.buildCodeAssets) return const {};
  return trimmedPathEnvironment(
    checkoutDir: Directory.fromUri(input.packageRoot.resolve('../..')).path,
    toolchainDir: Directory.fromUri(input.packageRoot.resolve(_cratePath)).path,
    targetTriple: rustTargetTriple(input.config.code),
  );
}

// rquickjs runs bindgen on Android, which must load the NDK's libclang; Linux
// NDKs before r26 keep it under lib64, later ones and every macOS NDK under lib.
Map<String, String> _bindgenEnvironment(BuildInput input) {
  if (!input.config.buildCodeAssets ||
      input.config.code.targetOS != OS.android) {
    return const {};
  }
  final compiler = input.config.code.cCompiler?.compiler;
  if (compiler == null) {
    return const {};
  }
  final llvmRoot = File.fromUri(compiler).parent.parent;
  final envPath = Platform.environment['LIBCLANG_PATH'];
  if (envPath != null && envPath.isNotEmpty) {
    final envDir = Directory(envPath);
    if (envDir.existsSync() && envDir.listSync().any(_isLibclang)) {
      final result = <String, String>{'LIBCLANG_PATH': envDir.path};
      final targetTriple = rustTargetTriple(input.config.code);
      final targetTripleEnvVar = targetTriple.replaceAll('-', '_');
      final ndkSysrootTriple = switch (targetTriple) {
        'armv7-linux-androideabi' => 'arm-linux-androideabi',
        _ => targetTriple,
      };
      final sysroot = '${llvmRoot.path}/sysroot'.replaceAll(r'\', '/');
      final args = <String>[
        '--sysroot=$sysroot',
        '-I$sysroot/usr/include/$ndkSysrootTriple',
      ];
      final builtinInclude = _findClangBuiltinInclude(llvmRoot);
      if (builtinInclude != null) {
        args
          ..add('-isystem')
          ..add(builtinInclude.replaceAll(r'\', '/'));
      }
      result['BINDGEN_EXTRA_CLANG_ARGS_$targetTripleEnvVar'] = args.join(' ');
      return result;
    }
  }
  for (final name in const ['lib', 'lib64', 'bin']) {
    final directory = Directory(
      '${llvmRoot.path}${Platform.pathSeparator}$name',
    );
    if (directory.existsSync() && directory.listSync().any(_isLibclang)) {
      return {'LIBCLANG_PATH': directory.path};
    }
  }
  throw StateError(
    'No libclang under ${llvmRoot.path} (lib, lib64, or bin) and no valid '
    'LIBCLANG_PATH; cannot run bindgen for rquickjs',
  );
}

String? _findClangBuiltinInclude(Directory llvmRoot) {
  final clangDir = Directory(
    '${llvmRoot.path}${Platform.pathSeparator}lib${Platform.pathSeparator}clang',
  );
  if (!clangDir.existsSync()) return null;
  for (final entry in clangDir.listSync()) {
    if (entry is! Directory) continue;
    final include = Directory('${entry.path}${Platform.pathSeparator}include');
    if (File(
      '${include.path}${Platform.pathSeparator}stdbool.h',
    ).existsSync()) {
      return include.path;
    }
  }
  return null;
}

bool _isLibclang(FileSystemEntity entity) {
  return entity.path.split(Platform.pathSeparator).last.startsWith('libclang.');
}
