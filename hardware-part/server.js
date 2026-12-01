
const express = require("express");

const app = express();

let command = "NONE";

app.get("/activate", (req, res) => {
    command = "ACTIVATE";

    res.json({
        success: true,
        message: "Servo and buzzer activated"
    });
});

app.get("/command", (req, res) => {
    const currentCommand = command;
    command = "NONE";

    res.send(currentCommand);
});

app.listen(3000, () => {
    console.log("Server running on port 3000");
});
