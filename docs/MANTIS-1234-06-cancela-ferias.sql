BEGIN;

DO $$
DECLARE
  v_codfuncionario        bigint := 4669;
  v_codferias             bigint := 43429;
  v_codinforme_origem     bigint := 572821;

  v_dtinicio              timestamp := TIMESTAMP '2026-02-10 00:00:00';
  v_data_tramite          date := DATE '2026-02-10';
  v_data_solicitacao      date := DATE '2026-02-10';
  v_anoexercicio          smallint := 2025;

  v_codusuario_tramite    bigint := 126500300;
  v_justificativa_tramite varchar(1000) := 'MANTIS 0146024';

  v_codinforme_cancel     bigint;
  v_codcancel             bigint;
  v_rows                  int;

BEGIN
  RAISE NOTICE '--- MANTIS 0146024: INICIO ---';

  ------------------------------------------------------------------
  -- 1) Gerar novo informe de cancelamento
  ------------------------------------------------------------------
  INSERT INTO sa_garh.tb_informefuncionario (
      codtipodocumento,
      codcategoriainforme,
      codfuncionario,
      dthrinforme,
      dtemissaodocumento,
      descricao,
      dtiniciovalidade,
      ativo,
      anoexercicio
  )
  VALUES (
      3,
      103,
      v_codfuncionario,
      TIMESTAMP '2026-02-10 00:00:00.000',
      DATE '2026-02-10',
      E'INFORME CADASTRADO AUTOMATICAMENTE PELO SISTEMA GARH!\n-------------------\nDETALHES:\nMANTIS 0146024',
      v_dtinicio,
      true,
      v_anoexercicio
  )
  RETURNING codinformefuncionario INTO v_codinforme_cancel;

  RAISE NOTICE '1) Informe cancelamento gerado: %', v_codinforme_cancel;

  ------------------------------------------------------------------
  -- 2) Registrar cancelamento
  ------------------------------------------------------------------
  INSERT INTO sa_garh.tb_cancelar_suspender_ferias (
      codferias,
      datasolicitacao,
      tipo,
      codinforme
  )
  VALUES (
      v_codferias,
      v_data_tramite,
      1,
      v_codinforme_cancel
  )
  RETURNING codcancelarsuspender INTO v_codcancel;

  RAISE NOTICE '2) Registro cancelamento criado: %', v_codcancel;

  ------------------------------------------------------------------
  -- 3) Atualizar férias
  ------------------------------------------------------------------
  UPDATE sa_garh.tb_ferias
     SET ativo = false,
         fruido = false
   WHERE codferias = v_codferias
     AND codfuncionario = v_codfuncionario
     AND codinforme = v_codinforme_origem;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RAISE NOTICE '3) tb_ferias atualizada. Linhas: %', v_rows;

  ------------------------------------------------------------------
  -- 4) Inativar informe original
  ------------------------------------------------------------------
  UPDATE sa_garh.tb_informefuncionario
     SET ativo = false
   WHERE codinformefuncionario = v_codinforme_origem;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RAISE NOTICE '4) Informe original inativado. Linhas: %', v_rows;

  ------------------------------------------------------------------
  -- 5) Registrar trâmite
  ------------------------------------------------------------------
  INSERT INTO sa_garh.tb_tramite_ferias (
      codferias,
      codcancelarsuspender,
      status,
      datatramite,
      codusuario,
      justificativa
  )
  VALUES (
      v_codferias,
      v_codcancel,
      13,
      v_data_tramite,
      v_codusuario_tramite,
      v_justificativa_tramite
  );

  RAISE NOTICE '5) Trâmite inserido.';

  ------------------------------------------------------------------
  -- 6) Remover situação funcional temporária
  ------------------------------------------------------------------
  DELETE FROM sa_garh.tb_h_situacaofuncional
   WHERE codfuncionario = v_codfuncionario
     AND codsituacaofuncional = 8
     AND codinformeinicio = v_codinforme_origem
     AND temporaria = true;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RAISE NOTICE '6) Situação funcional removida. Linhas: %', v_rows;

  RAISE NOTICE '--- MANTIS 0146024: FIM OK ---';

END $$;

COMMIT;