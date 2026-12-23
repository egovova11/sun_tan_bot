package org.santan.configs;

import lombok.RequiredArgsConstructor;
import org.santan.SanTanBot;
import org.telegram.telegrambots.meta.TelegramBotsApi;
import org.telegram.telegrambots.meta.exceptions.TelegramApiException;

@RequiredArgsConstructor

public class TelegramInitializer {
  private final TelegramBotsApi botsApi;
  private final SanTanBot bot;

  /**
   * Registers the bot. A failure is propagated on purpose: it aborts the Spring context, so the
   * process exits with an error instead of looking alive while it cannot receive updates.
   */
  @SuppressWarnings("unused")
  public void init() throws TelegramApiException {
    botsApi.registerBot(bot);
    // The deployment waits for this exact line.
    System.out.println("Bot started successfully!");
  }
}
