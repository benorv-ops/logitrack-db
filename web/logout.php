<?php
// =========================================================
// LOGOUT: borra los datos de la sesion y vuelve al login
// =========================================================
require_once "comun.php";

session_unset();
session_destroy();

header("Location: login.php");
exit;
