import { Controller, Get } from '@nestjs/common';
import { AppService } from './app.service';

@Controller()
export class AppController {
  constructor(private readonly appService: AppService) {}

  @Get('ai-agent')
  getAIagent() {
    return this.appService.getAIagent();
  }

  @Get('llm')
  getLLM() {
    return this.appService.getLLM();
  }

  @Get('ai-tools')
  getAITools() {
    return this.appService.getAITools();
  }

  @Get('nlp-concepts')
  getNLPConcepts() {
    return this.appService.getNLPConcepts();
  }
}
// AI-TRACKING: eyJhaUxpbmVSZWYiOiIxMi0yNyIsInRvdGFsTGluZXMiOjI3LCJhaVVzYWdlIjo1NiwiYWlMaW5lcyI6MTUsImNvbnRyaWJ1dG9ycyI6W3sidGltZXN0YW1wIjoiMjAyNi0wOC0xM1QwMjo1NDozMVoiLCJhaUxpbmVzIjoxNSwiYWlMaW5lUmVmIjoiMTItMjciLCJ1c2VyTmFtZSI6IjIzNDMxMDYiLCJtb2RlbCI6IkdQVC01LjMtQ29kZXgiLCJ0b29sIjoiZ2l0aHViLWNvcGlsb3QifV19