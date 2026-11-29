package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
)

const version = "umber-1"

func main() {
	r := chi.NewRouter()
	r.Use(middleware.RequestID)

	r.Get("/", func(w http.ResponseWriter, req *http.Request) {
		body := map[string]string{
			"app":        "kpz-app",
			"stack":      "go",
			"dependency": "github.com/go-chi/chi/v5",
			"listen":     ":5838",
			"KPZ_OSCAR":  os.Getenv("KPZ_OSCAR"),
			"version":    version,
		}
		w.Header().Set("Content-Type", "application/json")
		if err := json.NewEncoder(w).Encode(body); err != nil {
			log.Println(err)
		}
	})

	log.Println("kpz-app listening on :5838")
	log.Fatal(http.ListenAndServe(":5838", r))
}
