/// <reference types="expo/types" />

declare var global: {
  __DEV__: boolean;
};

interface Process {
  env: {
    [key: string]: string | undefined;
  };
}

declare var process: Process;
