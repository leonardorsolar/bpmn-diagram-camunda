import { Client, logger } from 'camunda-external-task-client-js';

const baseUrl = process.env.CAMUNDA_URL ?? 'http://localhost:8081/engine-rest';

const client = new Client({
  baseUrl,
  asyncResponseTimeout: 10000, // long polling: espera até 10s por tarefas novas
  use: logger,
});

client.subscribe('charge-card', async ({ task, taskService }) => {
  const amount = task.variables.get('amount');
  const item = task.variables.get('item');

  console.log(`💳 Cobrando R$ ${amount} pelo item ${item}`);

  await taskService.complete(task);
});

console.log(`Worker escutando o tópico "charge-card" em ${baseUrl}`);
