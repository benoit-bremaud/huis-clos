import { HealthController } from './health.controller';

describe('HealthController', () => {
  afterEach(() => {
    jest.useRealTimers();
  });

  it('reports ok with the service name and an ISO timestamp', () => {
    jest.useFakeTimers().setSystemTime(new Date('2026-12-18T00:00:00Z'));

    expect(new HealthController().check()).toEqual({
      status: 'ok',
      timestamp: '2026-12-18T00:00:00.000Z',
      service: 'huis-clos-backend',
    });
  });
});
