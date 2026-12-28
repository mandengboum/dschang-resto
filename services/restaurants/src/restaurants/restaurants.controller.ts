import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  Patch,
  Post,
  Query,
  type PipeTransform,
} from '@nestjs/common';
import { Moi, type Identite } from '../commun/identite.js';
import { lireFiltres, RestaurantsService } from './restaurants.service.js';

/** Les identifiants sont enregistrés en minuscules. */
class Minuscules implements PipeTransform<string, string> {
  transform(id: string) {
    return id.toLowerCase();
  }
}

@Controller()
export class RestaurantsController {
  constructor(@Inject(RestaurantsService) private readonly service: RestaurantsService) {}

  @Get('categories')
  categories(@Moi() moi: Identite) {
    return this.service.categories(moi);
  }

  @Get('restaurants')
  lister(@Query() q: Record<string, unknown>) {
    return this.service.lister(lireFiltres(q));
  }

  @Post('restaurants')
  inscrire(@Moi() moi: Identite, @Body() corps: unknown) {
    return this.service.inscrire(moi, corps);
  }

  // Déclarée avant restaurants/:id pour ne pas être prise pour un identifiant.
  @Get('restaurants/mes-restaurants')
  mesRestaurants(@Moi() moi: Identite) {
    return this.service.mesRestaurants(moi);
  }

  @Get('restaurants/:id')
  lire(@Param('id', Minuscules) id: string, @Moi() moi: Identite) {
    return this.service.lire(id, moi);
  }

  @Patch('restaurants/:id')
  modifier(@Param('id', Minuscules) id: string, @Moi() moi: Identite, @Body() corps: unknown) {
    return this.service.modifier(id, moi, corps);
  }

  @Post('restaurants/:id/plats')
  creerPlat(@Param('id', Minuscules) id: string, @Moi() moi: Identite, @Body() corps: unknown) {
    return this.service.creerPlat(id, moi, corps);
  }

  @Patch('restaurants/:id/plats/:platId')
  modifierPlat(
    @Param('id', Minuscules) id: string,
    @Param('platId', Minuscules) platId: string,
    @Moi() moi: Identite,
    @Body() corps: unknown,
  ) {
    return this.service.modifierPlat(id, platId, moi, corps);
  }

  @Delete('restaurants/:id/plats/:platId')
  @HttpCode(204)
  async supprimerPlat(
    @Param('id', Minuscules) id: string,
    @Param('platId', Minuscules) platId: string,
    @Moi() moi: Identite,
  ) {
    await this.service.supprimerPlat(id, platId, moi);
  }

  @Get('recherche/plats')
  rechercher(@Query() q: Record<string, unknown>) {
    return this.service.rechercherPlats(lireFiltres(q));
  }

  @Get('admin/restaurants')
  listerAdmin(@Moi() moi: Identite, @Query('statut') statut?: string) {
    return this.service.listerAdmin(moi, statut);
  }

  @Post('admin/restaurants/:id/decision')
  @HttpCode(200)
  decider(@Param('id', Minuscules) id: string, @Moi() moi: Identite, @Body() corps: unknown) {
    return this.service.decider(id, moi, corps);
  }
}
