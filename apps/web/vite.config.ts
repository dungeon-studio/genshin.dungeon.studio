// SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
// SPDX-License-Identifier: MIT

import { execSync } from 'child_process';
import fs from 'fs';
import path from 'path';

import { codecovVitePlugin } from '@codecov/vite-plugin';
import react from '@vitejs/plugin-react';
import { defineConfig, type Plugin } from 'vite';

import { brandIndexHtml } from './scripts/environment-branding.ts';
import { siteFilesPlugin } from './scripts/site-files-plugin';
import {
  ENVIRONMENT_NAMES,
  isEnvironmentName,
  resolveEnvironment,
} from './src/lib/environments.ts';

const requiredEnvVars: readonly string[] = [
  'VITE_FIREBASE_API_KEY',
  'VITE_FIREBASE_AUTH_DOMAIN',
  'VITE_FIREBASE_PROJECT_ID',
  'VITE_FIREBASE_STORAGE_BUCKET',
  'VITE_FIREBASE_MESSAGING_SENDER_ID',
  'VITE_FIREBASE_APP_ID',
  'VITE_API_BASE_URL',
  'VITE_SITE_ORIGIN',
];

function packageVersion(): string {
  const { version } = JSON.parse(
    fs.readFileSync(path.resolve(__dirname, 'package.json'), 'utf-8'),
  ) as { version: string };
  return version;
}

function shortSha(): string {
  try {
    return execSync('git rev-parse --short HEAD', { encoding: 'utf-8' }).trim();
  } catch {
    return 'unknown';
  }
}

const appVersion: string = packageVersion();
const buildSha: string = shortSha();

// Writes the report beside the bundle instead of uploading it, which is how
// scripts/verify-bundle-stats.ts inspects what the plugin collected.
const bundleStatsDryRun: boolean = process.env.CODECOV_BUNDLE_DRY_RUN === 'true';

const devServerPort = 5173;
const devServerOrigin = `http://localhost:${devServerPort}`;

// The end-to-end job in .github/workflows/ci.yml serves the production build
// here.
const previewPort = 4173;

/** Vite types its resolved env as `any` per key; an unset var reads as `''` here. */
function readEnv(env: Record<string, unknown>, key: string): string | undefined {
  const value = env[key];
  return typeof value === 'string' && value !== '' ? value : undefined;
}

function assertKnownEnvironment(env: Record<string, unknown>): void {
  // Unset is the documented default, but a typo would otherwise resolve to dev
  // and quietly badge a production build as alpha.
  const appEnv = readEnv(env, 'VITE_APP_ENV');

  if (appEnv !== undefined && !isEnvironmentName(appEnv)) {
    throw new Error(`VITE_APP_ENV must be one of ${ENVIRONMENT_NAMES.join(', ')}; got '${appEnv}'`);
  }
}

function assertRequiredEnv(env: Record<string, unknown>): void {
  const missing = requiredEnvVars.filter((key) => readEnv(env, key) === undefined);

  if (missing.length > 0) {
    throw new Error(`Missing required environment variables:\n  ${missing.join('\n  ')}`);
  }
}

// .github/workflows/deploy.yml injects these for deployed builds. Failing here
// keeps the dev fallbacks in lib/firebase.ts and lib/api.ts out of any shipped
// bundle.
function validateEnv(): Plugin {
  return {
    name: 'validate-env',
    configResolved(config) {
      assertKnownEnvironment(config.env);

      if (config.command !== 'build') return;

      assertRequiredEnv(config.env);
    },
  };
}

// Runs on the dev server too, so a local tab carries the same markers a
// deployed one does. `post` so the HTML it rewrites is the final document.
function environmentBranding(): Plugin {
  // configResolved supplies these; nothing outside this plugin reads them.
  let appEnv: string | undefined;
  let origin = devServerOrigin;

  return {
    name: 'environment-branding',
    configResolved(config) {
      appEnv = readEnv(config.env, 'VITE_APP_ENV');
      origin = readEnv(config.env, 'VITE_SITE_ORIGIN') ?? devServerOrigin;
    },
    transformIndexHtml: {
      order: 'post',
      handler: (html: string) => brandIndexHtml(html, resolveEnvironment(appEnv), origin),
    },
  };
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [
    react(),
    // Uploads from inside `vite build`, so the token has to reach this process:
    // turbo's strict env mode drops it unless `build.passThroughEnv` in
    // turbo.json lists it. Keying on the token confines uploads to CI.
    // scripts/verify-bundle-stats.ts guards the collection this relies on.
    codecovVitePlugin({
      enableBundleAnalysis: bundleStatsDryRun || process.env.CODECOV_TOKEN !== undefined,
      bundleName: 'web',
      uploadToken: process.env.CODECOV_TOKEN,
      dryRun: bundleStatsDryRun,
      telemetry: false,
    }),
    validateEnv(),
    environmentBranding(),
    siteFilesPlugin(),
    {
      name: 'generate-version',
      closeBundle() {
        const timestamp = new Date().toISOString();
        const metadata = { version: appVersion, sha: buildSha, timestamp };
        const distPath = path.resolve(__dirname, 'dist');
        fs.writeFileSync(path.join(distPath, 'version.json'), JSON.stringify(metadata, null, 2));
      },
    },
  ],
  define: {
    __APP_VERSION__: JSON.stringify(appVersion),
    __BUILD_SHA__: JSON.stringify(buildSha),
  },
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  server: {
    port: devServerPort,
    // Bind to 0.0.0.0 instead of localhost to allow access from host machine when running in DevContainer.
    // The DevContainer's network is isolated; binding to all interfaces exposes the server to the host.
    // Without this, http://localhost:5173 would timeout from the host browser.
    host: '0.0.0.0',
    proxy: {
      '/api': {
        target: 'http://localhost:8080',
        changeOrigin: true,
      },
    },
  },
  // Fails on a taken port instead of moving to the next free one, away from the
  // origin the end-to-end job targets.
  preview: {
    port: previewPort,
    strictPort: true,
  },
});
