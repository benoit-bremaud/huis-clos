import { I18nextProvider } from 'react-i18next';
import { Stack } from 'expo-router';
import i18n from '../services/i18n';

export default function Layout() {
  return (
    <I18nextProvider i18n={i18n}>
      <Stack
        screenOptions={{
          headerShown: false
        }}
      />
    </I18nextProvider>
  );
}
