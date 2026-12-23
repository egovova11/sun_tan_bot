package org.santan.configs;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import org.junit.jupiter.api.Test;
import org.santan.SanTanBot;
import org.telegram.telegrambots.meta.TelegramBotsApi;
import org.telegram.telegrambots.meta.exceptions.TelegramApiException;

class TelegramInitializerTest {
  TelegramBotsApi botsApi = mock(TelegramBotsApi.class);
  SanTanBot bot = mock(SanTanBot.class);
  TelegramInitializer initializer = new TelegramInitializer(botsApi, bot);

  @Test
  void init_registersBot() throws TelegramApiException {
    initializer.init();
    verify(botsApi).registerBot(bot);
  }

  @Test
  void init_propagatesRegistrationFailure() throws TelegramApiException {
    TelegramApiException failure = new TelegramApiException("Unauthorized");
    when(botsApi.registerBot(bot)).thenThrow(failure);

    assertSame(failure, assertThrows(TelegramApiException.class, initializer::init));
  }
}
