import { ExpoConfig } from 'expo/config';

const config: ExpoConfig = {
  name: 'Huis Clos',
  slug: 'huis-clos',
  version: '1.0.0',
  orientation: 'portrait',
  // Native only: a web target needs react-native-web and its own config (#66)
  platforms: ['ios', 'android'],
  icon: './src/assets/icon.png',
  userInterfaceStyle: 'light',
  assetBundlePatterns: ['**/*'],
  ios: {
    supportsTablet: true,
    bundleIdentifier: 'app.huisclos.mobile'
  },
  android: {
    adaptiveIcon: {
      foregroundImage: './src/assets/adaptive-icon.png',
      backgroundColor: '#ffffff'
    },
    package: 'app.huisclos.mobile'
  },
  plugins: [
    'expo-router'
  ]
};

export default config;
